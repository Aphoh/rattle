# SPDX-License-Identifier: Apache-2.0
"""Thins the numbered corpora of Gen.lean into one DecodeCorpus.antt and one ExecCorpus.antt.

    python3 thin.py 2                  keeps at most 2 words of each shape
    python3 thin.py                    only counts
    python3 thin.py --words FILE OUT   writes the words that the tests in FILE name

A shape is the decoded instruction without its numbers. The corpora are in ../antt/AArch64/Conformance, and
thinning removes the numbered files. `--words` writes each word as 4 bytes, little-endian, which is what
Gen.lean and GenFpNeon.lean read.
"""
import collections
import pathlib
import re
import sys

CORPORA = pathlib.Path(__file__).resolve().parent.parent / "antt/AArch64/Conformance"
SPDX = "-- SPDX-License-Identifier: Apache-2.0\n"
DECODE_HEAD = (SPDX +
               "-- Written by the DeepMind decoder through arm64-model/conformance/Gen.lean, and thinned by thin.py.\n"
               "-- `decode w` is what Lean gives, for up to {most} words of each shape of instruction.\n")
EXEC_HEAD = (SPDX +
             "-- Written by the DeepMind model through arm64-model/conformance/Gen.lean, and thinned by thin.py.\n"
             "-- `execInstPure` from `start` is what Lean gives. Each test lists the observed values that differ from"
             " `start`.\n")


def write_words(source, target):
    named = re.findall(r"^[wd]0x([0-9a-f]+) : ", source.read_text(), re.MULTILINE)
    words = sorted({int(word, 16) for word in named})
    target.write_bytes(b"".join(word.to_bytes(4, "little") for word in words))


def numbered_files(kind):
    return sorted(CORPORA.glob(f"{kind}Corpus[0-9]*.antt"), key=lambda path: int(re.findall(r"\d+", path.name)[-1]))


def read_tests(kind):
    """The word and the text of each test, in the order of the numbered files."""
    tests = []
    for path in numbered_files(kind):
        # A blank line ends the head and each test.
        for block in path.read_text().split("\n\n")[1:]:
            block = block.strip("\n")
            if not block:
                continue
            named = re.match(r"\w0x([0-9a-f]+) : ", block)
            assert named, (path, block[:80])
            tests.append((named[1], block))
    return tests


def shape(test):
    expected = test.split("≡", 1)[1].split("\n")[0]
    return re.sub(r"0x[0-9a-f]+ # \d+", "#", expected)


def use_lines(kind, body):
    """The `use` lines of the numbered files, merged, with only the names that the body needs."""
    imported = collections.defaultdict(set)
    for path in numbered_files(kind):
        for module, names in re.findall(r"^use (\S+)\.\{([^}]*)\}", path.read_text(), re.MULTILINE):
            imported[module] |= {name.strip() for name in names.split(",")}
    words = set(re.findall(r"[A-Za-z_][A-Za-z0-9_-]*", body))
    lines = []
    for module, names in sorted(imported.items()):
        # An operator or `[]` is not a word of the body, so it always stays.
        needed = sorted(name for name in names if "◌" in name or name == "[]" or name in words)
        if needed:
            lines.append(f"use {module}.{{{', '.join(needed)}}}")
    return "\n".join(lines)


def write_corpus(kind, head, tests):
    body = "\n\n".join(tests)
    text = head + use_lines(kind, body) + "\n\n" + body + "\n"
    for path in numbered_files(kind):
        path.unlink()
    (CORPORA / f"{kind}Corpus.antt").write_text(text)


def thin(arguments):
    decode_tests = read_tests("Decode")
    exec_tests = dict(read_tests("Exec"))
    assert decode_tests, "no numbered corpus: run Gen.lean first"
    shapes = collections.defaultdict(list)
    for word, test in decode_tests:
        shapes[shape(test)].append((word, test))
    print(len(decode_tests), len(exec_tests), "shapes", len(shapes))
    for most in (1, 2, 3, 5):
        print(most, sum(min(most, len(tests)) for tests in shapes.values()))
    if not arguments:
        return
    most = int(arguments[0])
    kept = [pair for tests in shapes.values() for pair in tests[:most]]
    kept.sort(key=lambda pair: int(pair[0], 16))
    write_corpus("Decode", DECODE_HEAD.format(most=most), [test for _, test in kept])
    write_corpus("Exec", EXEC_HEAD, [exec_tests[word] for word, _ in kept if word in exec_tests])


arguments = sys.argv[1:]
if arguments[:1] == ["--words"]:
    write_words(*map(pathlib.Path, arguments[1:]))
else:
    thin(arguments)
