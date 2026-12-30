#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Compares the thread machine with Arm's own memory model, and writes the AnTT tests.

herd7 gives the results that Arm allows for small programs. For each result that the thread machine
has too, this script finds the moves of a run and writes them for `Replay.antt`, so AnTT checks that
the machine has the result. The script prints the results that only Arm has.

    generate.py HERD7 FILES PROGRAMS        # writes to a new project and has `antt` check it
    generate.py HERD7 FILES PROGRAMS OUT    # writes OUT/Runs0.antt and so on, with PROGRAMS in each
    generate.py HERD7 --race-free PROGRAMS  # compares programs that have no race, and writes nothing

The first form needs `antt` on PATH or in ANTT. JOBS sets how many processes run at once.
The file `src/Runs0.antt` comes from `generate.py herd7 1 40 src`.
"""

import collections
import itertools
import json
import multiprocessing
import os
import random
import re
import subprocess
import sys
import tempfile
import textwrap

# A program is a tuple of threads, and a thread is a tuple of these. An operation with `needs`, a
# pair (i, value), ends its thread unless the result of the thread's operation i is that value.
Op = collections.namedtuple("Op", "kind place value needs", defaults=[None])

KINDS = ["ldr", "ldar", "str", "stlr", "swpal", "ldaddal", "casal"]  # `casal` expects 0
STORES = ("str", "stlr")  # the operations without a result
UNREACHED = 99

CLASSICS = [
    [[Op("str", 0, 1), Op("str", 1, 1)], [Op("ldr", 1, 0), Op("ldr", 0, 0)]],
    [[Op("str", 0, 1), Op("swpal", 1, 1)], [Op("ldar", 1, 0), Op("ldr", 0, 0)]],
    [[Op("str", 0, 1), Op("swpal", 1, 1)], [Op("ldar", 1, 0), Op("ldr", 0, 0, (0, 1))]],
    [[Op("str", 0, 1), Op("ldr", 1, 0)], [Op("str", 1, 1), Op("ldr", 0, 0)]],
    [[Op("swpal", 0, 1), Op("ldr", 1, 0)], [Op("swpal", 1, 1), Op("ldr", 0, 0)]],
    [[Op("swpal", 0, 1), Op("ldar", 1, 0)], [Op("swpal", 1, 1), Op("ldar", 0, 0)]],
    [[Op("ldr", 0, 0), Op("str", 1, 1)], [Op("ldr", 1, 0), Op("str", 0, 1)]],
    [[Op("ldar", 0, 0), Op("str", 1, 1)], [Op("ldar", 1, 0), Op("str", 0, 1)]],
    [[Op("swpal", 0, 1), Op("swpal", 1, 1)], [Op("ldr", 1, 0), Op("ldar", 0, 0)]],
    [[Op("swpal", 0, 1), Op("swpal", 1, 1)], [Op("ldr", 1, 0), Op("ldr", 0, 0)]],
    [[Op("str", 0, 5), Op("casal", 1, 1)], [Op("swpal", 1, 2), Op("ldar", 0, 0)]],
    [[Op("str", 0, 1)], [Op("ldr", 0, 0), Op("ldr", 0, 0)]],
    [[Op("str", 0, 1), Op("stlr", 1, 1)], [Op("ldar", 1, 0), Op("ldr", 0, 0, (0, 1))]],
    [[Op("stlr", 0, 1), Op("ldr", 1, 0)], [Op("stlr", 1, 1), Op("ldr", 0, 0)]],
    [[Op("str", 0, 1), Op("ldaddal", 1, 1)], [Op("ldar", 1, 0), Op("ldr", 0, 0, (0, 1))]],
    [[Op("ldaddal", 0, 1), Op("ldr", 1, 0)], [Op("ldaddal", 1, 1), Op("ldr", 0, 0)]],
]


def replaced(table, index, value):
    return table[:index] + (value,) + table[index + 1 :]


# ## Arm


def assembly(thread, end):
    lines = []
    for i, op in enumerate(thread):
        if op.needs:
            lines += [f"CMP W{10 + op.needs[0]},#{op.needs[1]}", f"B.NE {end}"]
        at, result = f"[X{op.place}]", f"W{10 + i}"
        lines += {
            "ldr": [f"LDR {result},{at}"],
            "ldar": [f"LDAR {result},{at}"],
            "str": [f"MOV W2,#{op.value}", f"STR W2,{at}"],
            "stlr": [f"MOV W2,#{op.value}", f"STLR W2,{at}"],
            "swpal": [f"MOV W2,#{op.value}", f"SWPAL W2,{result},{at}"],
            "ldaddal": [f"MOV W2,#{op.value}", f"LDADDAL W2,{result},{at}"],
            "casal": [f"MOV {result},#0", f"MOV W2,#{op.value}", f"CASAL {result},W2,{at}"],
        }[op.kind]
    return lines + [f"{end}:"]


def loaded(program):
    """The operations that have a result: their threads and indices."""
    threads = enumerate(program)
    return [(t, i) for t, thread in threads for i, op in enumerate(thread) if op.kind not in STORES]


def litmus(name, program):
    columns = [assembly(thread, f"L{t}") for t, thread in enumerate(program)]
    rows = itertools.zip_longest(*columns, fillvalue="")
    threads = range(len(program))
    start = " ".join(f"{t}:X0=x; {t}:X1=y;" for t in threads)
    start += "".join(f" {t}:X{10 + i}={UNREACHED};" for t, i in loaded(program))
    shown = " ".join(f"{t}:X{10 + i};" for t, i in loaded(program))
    lines = [" | ".join(f"P{t}" for t in threads), *map(" | ".join, rows)]
    code = "".join(f" {line} ;\n" for line in lines)
    return f"AArch64 {name}\n{{ x=0; y=0; {start} }}\n{code}locations [{shown} x; y;]\nforall (x=0)\n"


def arm_results(herd, program):
    """What each operation with a result finds, then the last x and y. None if herd7 is too slow."""
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, "T.litmus")
        with open(path, "w") as file:
            file.write(litmus("T", program))
        try:
            run = subprocess.run([herd, path], capture_output=True, text=True, timeout=30)
        except subprocess.TimeoutExpired:
            return None
    if run.returncode or run.stderr.strip():
        raise RuntimeError(run.stderr)
    keys = [f"{t}:X{10 + i}" for t, i in loaded(program)] + ["[x]", "[y]"]
    results = set()
    for line in run.stdout.splitlines():
        found = dict(re.findall(r"(\S+)=(-?\d+);", line))
        if all(key in found for key in keys):
            results.add(tuple(int(found[key]) for key in keys))
    assert len(results) == int(re.search(r"^States (\d+)", run.stdout, re.M)[1]), run.stdout
    return results


# ## The thread machine


def with_older(older, writer, place, before, value):
    """Every other thread can still find what the writer replaces."""
    if before == value:
        return older
    return tuple(old if t == writer else old | {(place, before)} for t, old in enumerate(older))


def updated(op, before):
    """What an atomic update writes over `before`, or None if `op` makes no update there."""
    if op.kind == "ldaddal":
        return before + op.value
    return op.value if op.kind == "swpal" or (op.kind == "casal" and before == 0) else None


def machine_results(program):
    """Each result of `Machine.antt`, with the state and move before each state of one run."""
    threads = range(len(program))
    none = tuple(() for _ in threads)
    start = (none, (0, 0), none, tuple(frozenset() for _ in threads), tuple(False for _ in threads))
    came_from, todo, results = {start: None}, collections.deque([start]), {}
    while todo:
        state = todo.popleft()
        found, ram, buffers, older, ended = state
        nexts = []
        for t in threads:
            for skipped, (place, value, loose) in enumerate(buffers[t]):
                # Only a plain store can land before an older one, of another place.
                if not skipped or loose and all(place != it[0] for it in buffers[t][:skipped]):
                    own = frozenset(it for it in older[t] if it[0] != place)
                    after = replaced(with_older(older, t, place, ram[place], value), t, own)
                    left = replaced(buffers, t, buffers[t][:skipped] + buffers[t][skipped + 1 :])
                    move = ("lands", t, skipped)
                    nexts.append((move, (found, replaced(ram, place, value), left, after, ended)))
            if ended[t] or len(found[t]) == len(program[t]):
                continue
            op = program[t][len(found[t])]
            if op.needs and found[t][op.needs[0]] != op.needs[1]:
                nexts.append((("stops", t), (found, ram, buffers, older, replaced(ended, t, True))))
                continue
            waiting = [value for place, value, _ in buffers[t] if place == op.place]
            now = waiting[-1] if waiting else ram[op.place]
            finds = lambda value: replaced(found, t, found[t] + (value,))
            synchronized = lambda older: replaced(older, t, frozenset())
            if op.kind in STORES:
                buffer = replaced(buffers, t, buffers[t] + ((op.place, op.value, op.kind == "str"),))
                nexts.append((("stores", t), (finds(0), ram, buffer, older, ended)))
            elif op.kind == "ldr":
                nexts.append((("runs", t), (finds(now), ram, buffers, older, ended)))
                for place, value in older[t]:
                    if place == op.place and not waiting:
                        move = ("finds_older", t, value)
                        nexts.append((move, (finds(value), ram, buffers, older, ended)))
            elif op.kind == "ldar" or (op.kind == "casal" and now != 0):
                nexts.append((("runs", t), (finds(now), ram, buffers, synchronized(older), ended)))
            elif not buffers[t]:
                new = updated(op, now)
                after = synchronized(with_older(older, t, op.place, now, new))
                ram_after = replaced(ram, op.place, new)
                nexts.append((("runs", t), (finds(now), ram_after, buffers, after, ended)))
        for move, after in nexts:
            if after not in came_from:
                came_from[after] = (state, move)
                todo.append(after)
        if not nexts:
            reached = [found[t][i] if i < len(found[t]) else UNREACHED for t, i in loaded(program)]
            results.setdefault((*reached, *ram), state)
    return results, came_from


def next_op(program, state, t):
    found, ended = state[0][t], state[4][t]
    if ended or len(found) == len(program[t]):
        return None
    op = program[t][len(found)]
    return None if op.needs and found[op.needs[0]] != op.needs[1] else op


def races(program, state, t, other):
    """What `IsApart` in `Runs.antt` rules out: `other` disturbs the next access of `t`, a plain one."""
    _, ram, buffers, _, _ = state
    mine, theirs = next_op(program, state, t), next_op(program, state, other)
    if t == other or not mine or mine.kind not in ("ldr", "str"):
        return False
    if any(place == mine.place for place, _, _ in buffers[other]):
        return True
    if not theirs or theirs.place != mine.place:
        return False
    waits = any(place == mine.place for place, _, _ in buffers[t])
    new = updated(theirs, ram[mine.place])
    changes = new is not None and not buffers[other] and ram[mine.place] != new
    return mine.kind == "str" or (changes and not waits)


def find_race(program, states):
    """A state in which two threads race, and the two."""
    pairs = list(itertools.permutations(range(len(program)), 2))
    return next(((s, *pair) for s in states for pair in pairs if races(program, s, *pair)), None)


def replay(came_from, state):
    """The moves to a state, as `Replay.antt` has them: a store that lands early stays, but empty."""
    moves = []
    while came_from[state]:
        state, move = came_from[state]
        moves.append(move)
    lines, waits = [], collections.defaultdict(list)
    for kind, t, *rest in reversed(moves):
        if kind == "lands":
            index = [i for i, is_full in enumerate(waits[t]) if is_full][rest[0]]
            lines.append(f"lands_early {t} {index}" if index else f"lands {t}")
            waits[t][index] = False
            if not index:
                waits[t].pop(0)
            while waits[t] and not waits[t][0]:
                lines.append(f"lands {t}")
                waits[t].pop(0)
        else:
            lines.append(f"finds_older {t} {rest[0]}" if rest else f"runs {t}")
            if kind == "stores":
                waits[t].append(True)
    return lines


# ## The programs


def powers():
    """Values whose sums tell which of them `ldaddal` added."""
    return (1 << n for n in itertools.count())


def two_by_two():
    """Every program of two threads with two operations each that uses x and y, up to an exchange of
    x and y and one of the two threads."""
    seen = set()
    for kinds in itertools.product(KINDS, repeat=4):
        for rest in itertools.product((0, 1), repeat=3):
            places = (0, *rest)
            exchanged = tuple(place ^ places[2] for place in places[2:] + places[:2])
            if any(places) and (kinds[2:] + kinds[:2], exchanged) not in seen:
                seen.add((kinds, places))
                ops = [Op(*it) for it in zip(kinds, places, powers())]
                yield [ops[:2], ops[2:]]


def sample(seed):
    choose = random.Random(seed)
    sizes = [(2, 3), (3, 3), (2, 2, 2)][seed % 3]
    values = powers()
    kinds = ["ldr", "ldr", "ldar", "str", "str", "stlr", "swpal", "ldaddal", "casal"]
    program = [[Op(choose.choice(kinds), choose.randrange(2), next(values)) for _ in range(n)] for n in sizes]
    for t, thread in enumerate(program):
        for i in range(1, len(thread)):
            earlier = [j for j in range(i) if thread[j].kind not in STORES]
            if earlier and choose.random() < 0.45:
                j = choose.choice(earlier)
                others = [op for s, it in enumerate(program) if s != t for op in it]
                wrote = [op.value for op in others if op.place == thread[j].place and op.kind[:3] != "ldr"]
                wrote = [value for value in wrote if value]
                thread[i] = thread[i]._replace(needs=(j, choose.choice([0, *wrote])))
    return program


def guarded(seed):
    """A random program whose operations mostly wait for what an earlier load finds."""
    choose = random.Random(seed)
    sizes = [(3, 3), (3, 4), (2, 3, 2), (4, 3)][seed % 4]
    kinds = choose.choice(
        [
            ["ldr", "ldr", "str", "str", "ldar"],
            ["ldr", "str", "ldar", "swpal"],
            ["ldr", "str", "ldar", "casal", "swpal"],
            ["ldr", "ldr", "str", "str", "ldar", "stlr"],
            ["ldr", "str", "ldar", "ldaddal"],
            ["ldr", "str", "ldar", "stlr", "casal", "ldaddal"],
        ]
    )
    values = powers()
    program = [[Op(choose.choice(kinds), choose.randrange(2), next(values)) for _ in range(n)] for n in sizes]
    for t, thread in enumerate(program):
        for i in range(1, len(thread)):
            earlier = [j for j in range(i) if thread[j].kind not in STORES]
            if earlier and choose.random() < 0.85:
                j = choose.choice(earlier)
                others = [op for s, it in enumerate(program) if s != t for op in it]
                wrote = [op.value for op in others if op.place == thread[j].place and op.kind[:3] != "ldr"]
                thread[i] = thread[i]._replace(needs=(j, choose.choice([0, *wrote * 3])))
    return program


def race_free(seed):
    """The program of this seed and the machine's results, if it has no race and each thread has a plain load and store."""
    program = guarded(seed)
    if not all({"ldr", "str"} <= {op.kind for op in thread} for thread in program):
        return None
    threads = range(len(program))
    none = tuple(() for _ in threads)
    start = (none, (0, 0), none, tuple(frozenset() for _ in threads), tuple(False for _ in threads))
    # Most programs race at once, and this is far quicker than all their runs.
    if find_race(program, [start]):
        return None
    mine, came_from = machine_results(program)
    return None if find_race(program, came_from) else (program, set(mine))


def compare_race_free(herd, count, pool):
    """Compares `count` programs without a race, and says whether all have the same results on both."""
    programs = []
    for start in itertools.count(0, 20000):
        programs += filter(None, pool.map(race_free, range(start, start + 20000), chunksize=100))
        if len(programs) >= count:
            break
    programs = programs[:count]
    arms = pool.starmap(arm_results, [(herd, program) for program, _ in programs], chunksize=1)
    done = [(program, mine, arm) for (program, mine), arm in zip(programs, arms) if arm is not None]
    differ = [program for program, mine, arm in done if mine != arm]
    print(f"{len(done)} programs without a race, {len(programs) - len(done)} too slow for herd7")
    print(f"{len(differ)} of them have different results on Arm and on the machine")
    for program in differ[:3]:
        print([[tuple(op) for op in thread] for thread in program])
    return not differ


def compared(work):
    herd, program = work
    arm = arm_results(herd, program)
    if arm is None:
        return None
    mine, came_from = machine_results(program)
    runs = []
    for result in sorted(arm & mine.keys()):
        found, ram = mine[result][:2]
        runs.append((found, ram, replay(came_from, mine[result])))
    race = find_race(program, came_from)
    if race:
        race = (replay(came_from, race[0]), *race[1:])
    return program, runs, sorted(arm - mine.keys()), race


# ## The AnTT files

HEAD = """-- SPDX-License-Identifier: Apache-2.0

-- What Arm allows on small programs, as herd7 gives it. `generate.py` writes this file.

from RattleLitmus.Replay use
IMPORTS
from std.List use List, [], ◌∷◌
from std.Option use none, some
from std.Path use refl
"""

# What a file can use of `Replay.antt`.
NAMES = """Allows Op Races allowed casal finds_older lands lands_early ldaddal ldar ldr races runs stlr str
    swpal""".split()


def listed(items):
    items = [str(item) for item in items]
    return f"[ {', '.join(items)} ]" if items else "[]"


def spelled(op):
    kind = op.kind if op.kind in ("ldr", "ldar") else f"{op.kind} {op.value}"
    needs = f"some ({op.needs[0]}, {op.needs[1]})" if op.needs else "none"
    return f"record {{ kind = {kind}; place = {op.place}; needs = {needs} }}"


def antt(rows):
    parts = []
    for n, (program, runs, only_arm, race) in enumerate(rows):
        code = listed(listed(map(spelled, thread)) for thread in program)
        parts.append(f"\nabbrev program_{n} : List (List Op)\nprogram_{n} = {code}\n")
        for k, (found, ram, moves) in enumerate(runs):
            name, results = f"result_{n}_{k}", listed(map(listed, found))
            parts.append(f"\npub {name} : Allows program_{n} {results} {listed(ram)}\n")
            parts.append(f"{name} = allowed {listed(moves)} refl\n")
        if only_arm and race:
            moves, t, other = race
            parts.append(f"\n-- Arm has {len(only_arm)} more, by a race.\n")
            parts.append(f"pub race_{n} : Races program_{n}\n")
            parts.append(f"race_{n} = races {listed(moves)} {t} {other} refl\n")
    body = "".join(parts)
    used = ", ".join(name for name in NAMES if re.search(rf"\b{name}\b", body))
    imports = textwrap.fill(used, 100, initial_indent="    ", subsequent_indent="    ")
    return HEAD.replace("IMPORTS", imports) + body


def project(out, files):
    """Makes a project in `out` that checks its files `Runs0` and so on with the `Replay` beside this script."""
    here = os.path.dirname(os.path.abspath(__file__))
    with open(os.path.join(here, "antt-project.json")) as file:
        settings = json.load(file)
    mounts = {name: os.path.normpath(os.path.join(here, path)) for name, path in settings["mounts"].items()}
    settings |= {"name": "RattleLitmusRuns", "mounts": mounts | {"RattleLitmus": here}}
    os.mkdir(os.path.join(out, "src"))
    with open(os.path.join(out, "antt-project.json"), "w") as file:
        json.dump(settings, file, indent=2)
    with open(os.path.join(out, "src", "Lib.antt"), "w") as file:
        file.write("".join(f"pub mod Runs{n}\n" for n in range(files)))


def main():
    herd, jobs = sys.argv[1], int(os.environ.get("JOBS", 0)) or None
    if sys.argv[2] == "--race-free":
        with multiprocessing.Pool(jobs) as pool:
            sys.exit(not compare_race_free(herd, int(sys.argv[3]), pool))
    files, each = int(sys.argv[2]), int(sys.argv[3])
    pairs = list(two_by_two())
    random.Random(7).shuffle(pairs)
    programs = CLASSICS + pairs[: files * each // 2]
    programs += [sample(seed) for seed in range(files * each - len(programs))]
    with multiprocessing.Pool(jobs) as pool:
        rows = pool.map(compared, [(herd, program) for program in programs], chunksize=1)
        done = [row for row in rows if row]
    work = None if len(sys.argv) > 4 else tempfile.TemporaryDirectory()
    out = sys.argv[4] if work is None else os.path.join(work.name, "src")
    if work:
        project(work.name, files)
    for n in range(files):
        with open(os.path.join(out, f"Runs{n}.antt"), "w") as file:
            file.write(antt(done[n::files]))
    gaps = [row for row in done if row[2]]
    print(f"{len(done)} programs, {len(rows) - len(done)} too slow for herd7")
    print(f"{sum(len(row[1]) for row in done)} results that the machine has")
    print(f"{sum(len(row[2]) for row in gaps)} results of {len(gaps)} programs that only Arm has")
    unexplained = [row for row in gaps if not row[3]]
    print(f"{sum(not row[3] for row in done)} programs without a race, {len(unexplained)} of them there")
    checked = True
    if work:
        command = [os.environ.get("ANTT", "antt"), "check", "-j", str(jobs or os.cpu_count()), "src"]
        checked = subprocess.run(command, cwd=work.name).returncode == 0
        work.cleanup()
    sys.exit(bool(unexplained) or not checked)


if __name__ == "__main__":
    main()
