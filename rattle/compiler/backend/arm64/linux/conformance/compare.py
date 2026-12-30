#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Compares what the probe recorded with what `Judge.lean` says.

`compare.py prepare ARCH RAW CALLS` writes the calls as the model sees them, for the judge.
`compare.py report A64_RAW A64_VERDICTS X64_RAW X64_VERDICTS` writes the results.
"""

import json
import sys
from collections import Counter, defaultdict

import gen

EPERM, ENOSYS = 2**64 - 1, 2**64 - 38
MARK, CWD = 2**32, 2**64 - 100

# The probe does not make these calls, since they can change the whole machine.
BY_RULE = {"sync", "syncfs", "clock_settime", "settimeofday", "sethostname", "setdomainname"}


# `has_mark` and `read_back` of `arm64/linux/specs/Kernel.antt`.
def has_mark(how, flags, w):
    return {
        "Opens": lambda: w[0] == CWD,
        "BehindDirectory": lambda: w[0] == CWD,
        "BothBehindDirectory": lambda: w[0] == CWD and w[2] == CWD and w[4] == 0,
        "LinksInDirectory": lambda: w[1] == CWD,
        "Removes": lambda: w[0] == CWD and w[2] == flags,
        "Owns": lambda: w[0] == CWD and w[4] == flags,
        "Describes": lambda: w[0] == CWD and w[3] == flags,
        "AddsFirst": lambda: w[0] == MARK,
        "AddsSecond": lambda: w[1] == MARK,
        "AddsThird": lambda: w[2] == MARK,
    }.get(how, lambda: True)()


def swapped(f):
    return f % 2**14 + (f >> 16 & 3) * 2**14 + (f >> 14 & 3) * 2**16 + (f >> 18) * 2**18


def read_back(how, w):
    a, b, c, d, e, f = w
    return {
        "Opens": [b, swapped(c), d, 0, 0, 0],
        "BehindDirectory": [b, c, d, 0, 0, 0],
        "BothBehindDirectory": [b, d, 0, 0, 0, 0],
        "LinksInDirectory": [a, c, 0, 0, 0, 0],
        "Removes": [b, 0, 0, 0, 0, 0],
        "Owns": [b, c, d, 0, 0, 0],
        "Describes": [b, c, 0, 0, 0, 0],
        "AddsFirst": [0] * 6,
        "AddsSecond": [a, 0, 0, 0, 0, 0],
        "AddsThird": [a, b, 0, 0, 0, 0],
        "SwapsSecond": [a, swapped(b), c, d, e, f],
        "SwapsThird": [a, b, swapped(c), d, e, f],
    }.get(how, w)


def on_x86_64(number, words):
    """The number and the arguments that the kernel model gets (`Machine.antt`)."""
    for old, new, how, flags in gen.arrangements():
        if gen.renumber(new) == number and has_mark(how, flags, words):
            return old, read_back(how, words)
    for x86 in gen.numbers().values():
        if gen.renumber(x86) == number:
            return x86, words
    return 1000, words


def load(path):
    with open(path) as f:
        return [json.loads(line) for line in f if line.strip()]


def prepare(arch, raw, calls):
    known = set(gen.numbers().values())
    with open(calls, "w") as out:
        for r in load(raw):
            if "entry" not in r:
                continue
            x86, args = r["x86"], r["args"]
            if arch == "a64":
                x86, args = on_x86_64(r["nr"], r["args"])
            if x86 not in known:
                x86 = 1000
                continue
            call = {k: r[k] for k in ("case", "run", "seq", "result", "pid", "fill", "pre", "post")}
            call["x86"], call["args"] = x86, args
            out.write(json.dumps(call) + "\n")


def bytes_of(runs):
    return {start + i: b for start, data in runs for i, b in enumerate(data)}


def signed(result):
    return result - 2**64 if result >= 2**64 - 4095 else result


def judged(raw, verdicts):
    """Each record with its verdict and the bytes that the model promises and no run wrote."""
    records = [r for r in load(raw) if "entry" in r]
    by_key = {(v["case"], v["run"], v["seq"]): v for v in load(verdicts)}
    changed = defaultdict(set)
    for r in records:
        changed[r["case"], r["seq"]] |= set(bytes_of(r["post"]))
    for r in records:
        r["verdict"] = by_key.get((r["case"], r["run"], r["seq"]), {"verdict": "not judged"})
        inputs = bytes_of(r["pre"])
        promised = [a for start, n in r["verdict"].get("promised", []) for a in range(start, start + n)]
        r["unwritten"] = [a for a in promised if a not in changed[r["case"], r["seq"]] and a not in inputs]
        refused = r["result"] in (EPERM, ENOSYS) and not r["natural"]
        verdict = r["verdict"]["verdict"]
        if refused:
            r["status"] = "not tested"
        elif verdict == "forbids":
            r["status"] = "forbids"
        elif verdict == "no claim":
            r["status"] = "no claim"
        elif r["unwritten"]:
            r["status"] = "imprecise"
        elif verdict in ("permits", "exits"):
            r["status"] = "agrees"
        else:
            r["status"] = "not judged"
    return records


ORDER = ["forbids", "imprecise", "no claim", "not judged", "agrees", "not tested"]


def by_entry(records):
    found = defaultdict(Counter)
    for r in records:
        found[r["entry"]][r["status"]] += 1
    return found


def worst(counts):
    return next(s for s in ORDER if counts[s])


def summary(name, records):
    print(f"== {name}")
    cases = Counter(r["status"] for r in records)
    print("calls made (two runs of each case):", len(records))
    print("  " + ", ".join(f"{s}: {cases[s]}" for s in ORDER))
    entries = by_entry(records)
    table = [n for n, s in gen.entries() if s not in gen.only_x86()]
    runtime = [n for n, _ in gen.all_entries()[len(gen.entries()) :]]
    for title, names in (("table of programs", table), ("calls of the runtime", runtime)):
        states = Counter()
        missing = []
        for n in names:
            if n in entries:
                states[worst(entries[n])] += 1
            elif n in BY_RULE:
                states["not run: rule"] += 1
            elif n in ("rt_exit", "rt_exit_group", "exit_group"):
                states["ends the process"] += 1
            else:
                states["no record"] += 1
                missing.append(n)
        print(f"{title}: {len(names)} entries:", dict(states))
        if missing:
            print("  no record:", " ".join(missing))
        refused = [n for n in names if n in entries and worst(entries[n]) == "not tested"]
        if refused:
            print("  refused by the kernel in every case:", " ".join(refused))


def shown(r):
    args = ", ".join(hex(a) for a in r["args"])
    v = r["verdict"]
    text = f"{r['case']}:{r['seq']} {r['entry']} nr={r['nr']} ({args}) -> {signed(r['result'])}"
    if r["status"] == "forbids":
        for key in ("rejected", "stuck"):
            if v.get(key):
                text += f"\n      {key}: {v[key]}"
        if v.get("results"):
            text += f"\n      other results of the model: {[signed(x) for x in v['results']]}"
        if "differs" in v:
            a, model, kernel = v["differs"]
            text += f"\n      byte at {hex(a)}: model {model}, kernel {kernel}"
        written = sorted(bytes_of(r["post"]))
        if written:
            text += f"\n      kernel changed {len(written)} bytes, {hex(written[0])}..{hex(written[-1])}"
    if r["status"] == "imprecise":
        u = r["unwritten"]
        text += f"\n      model promises {len(u)} bytes that no run wrote, from {hex(u[0])}"
    return text


def details(name, records):
    for status in ("forbids", "imprecise", "no claim", "not judged", "not tested"):
        rows = [r for r in records if r["status"] == status and r["run"] == 0]
        # A call can differ in the second run only.
        first = {(r["case"], r["seq"]) for r in rows}
        rows += [r for r in records if r["status"] == status and r["run"] == 1 and (r["case"], r["seq"]) not in first]
        print(f"\n== {name}: {status}: {len(rows)} calls")
        for r in rows:
            print("  " + shown(r))


def ends(path, name):
    for r in load(path):
        if "ended" in r:
            expected = r["case"] in ("exit", "exit_group") and r["ended"] == 7 << 8
            state = "as the model says" if expected else "UNEXPECTED"
            print(f"{name}: case {r['case']} run {r['run']} ended with status {r['ended']}: {state}")


def differences(a64, x64):
    """Calls that give another result on the two processors, for the same program."""
    print("\n== AArch64 and x86-64 differ (first run, apart from addresses and numbers of tasks)")
    other = {(r["case"], r["seq"]): r for r in x64 if r["run"] == 0}
    for r in a64:
        if r["run"] != 0:
            continue
        o = other.get((r["case"], r["seq"]))
        if o is None or o["entry"] != r["entry"] or r["case"] == "identity" or r["entry"] == "rt_clone":
            continue
        a, b = signed(r["result"]), signed(o["result"])
        na, nb = len(bytes_of(r["post"])), len(bytes_of(o["post"]))
        same_result = a == b or (a > 2**24 and b > 2**24)
        if not same_result or abs(na - nb) > 2:
            print(f"  {r['case']}:{r['seq']} {r['entry']}: AArch64 {a} ({na} bytes), x86-64 {b} ({nb} bytes)")


def report(a64_raw, a64_verdicts, x64_raw, x64_verdicts):
    a64, x64 = judged(a64_raw, a64_verdicts), judged(x64_raw, x64_verdicts)
    summary("AArch64", a64)
    summary("x86-64 (control)", x64)
    ends(a64_raw, "AArch64")
    ends(x64_raw, "x86-64")
    details("AArch64", a64)
    details("x86-64", x64)
    differences(a64, x64)


if __name__ == "__main__":
    command, *args = sys.argv[1:]
    {"prepare": prepare, "report": report}[command](*args)
