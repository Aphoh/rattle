#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0

"""compare.py [options] TREE_A COMPILER_A TREE_B COMPILER_B [PACKAGE:NAME...]

Builds the programs with two compilers and compares the executables routine by routine. README.md
gives the details. It runs the BUILD files of both trees as Python.
"""
import argparse
import glob
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

LIBRARY_CRATES = "core,os,access,heap,global,alloc,std"
MODES = {"dev": [], "baseline": ["--baseline"], "o3": ["-O3"]}
PACKAGES = ["tests/programs/*", "tests/programs/*/*", "examples/zlib/*", "examples/zlib/*/*",
            "examples/zlib/*/*/*"]


def label(text, package):
    """A dependency as (package, name), or None for one in another repository."""
    if text.startswith("@"):
        return None
    if text.startswith("//"):
        path, _, name = text[2:].partition(":")
        return path, name or path.rsplit("/", 1)[-1]
    return package, text.lstrip(":")


class Tree:
    """The crates that the BUILD files of a checkout declare."""

    def __init__(self, checkout):
        self.root = os.path.abspath(os.path.join(checkout, "rattle"))
        self.packages = {}

    def package(self, package):
        if package in self.packages:
            return self.packages[package]
        found, scope = {}, {}

        def nothing(*args, **kwargs):
            return []

        def load(_file, *names, **renamed):
            for name in list(names) + list(renamed):
                scope.setdefault(name, nothing)

        def record(kind):
            def rule(*args, **kwargs):
                found[kwargs.get("name", "?")] = (kind, kwargs)
            return rule

        def files(include, **_):
            here = os.path.join(self.root, package)
            return [os.path.relpath(path, here) for pattern in include
                    for path in glob.glob(os.path.join(here, pattern), recursive=True)]

        scope.update(load=load, glob=files, select=lambda d: d.get("//conditions:default", []))
        for name in ["package", "exports_files", "config_setting", "filegroup", "licenses", "genrule"]:
            scope[name] = nothing
        for name in ["program_test", "rattle_binary", "rattle_library", "alias", "rattle_test"]:
            scope[name] = record(name)
        path = os.path.join(self.root, package, "BUILD.bazel")
        with open(path) as handle:
            exec(compile(handle.read(), path, "exec"), scope)
        self.packages[package] = found
        return found

    def target(self, at):
        package, name = at
        kind, attributes = self.package(package)[name]
        if kind == "alias":
            return self.target(label(attributes["actual"], package))
        return at, kind, attributes

    def programs(self):
        found = sorted(os.path.dirname(os.path.relpath(path, self.root)) for pattern in PACKAGES
                       for path in glob.glob(os.path.join(self.root, pattern, "BUILD.bazel")))
        for package in found:
            for name, (kind, _) in sorted(self.package(package).items()):
                if kind in ("program_test", "rattle_binary"):
                    yield package, name

    def root_of(self, package, attributes, stem):
        if "root" in attributes:
            return os.path.join(package, attributes["root"])
        for suffix in [".rs", ".rt"]:
            if os.path.exists(os.path.join(self.root, package, stem + suffix)):
                return os.path.join(package, stem + suffix)
        raise KeyError("no root file in " + package)

    def arguments(self, program):
        """What `rattle build` takes for a program: the options, and the crates, dependencies first."""
        order, seen, options = [], {}, []

        def visit(at, is_binary):
            at, _, attributes = self.target(at)
            if at in seen:
                return seen[at]
            for foreign in ["cc_deps", "rust_deps", "target"]:
                if attributes.get(foreign) is not None:
                    raise KeyError("it has " + foreign)
            name = at[1].replace(".", "_").replace("-", "_")
            deps = [label(it, at[0]) for it in attributes.get("deps", [])]
            if (is_binary or attributes.get("uses_core", True)) and at != ("library/core", "core"):
                deps = [("library/core", "core")] + deps
            below = [visit(it, False) for it in deps]
            root = self.root_of(at[0], attributes, "src/main" if is_binary else "src/lib")
            order.append("%s=%s" % (name, ",".join([root] + below)))
            for feature in attributes.get("crate_features", []):
                options.extend(["--feature", "%s/%s" % (name, feature)])
            if not attributes.get("debug_assertions", True):
                options.extend(["--no-debug-assertions", name])
            seen[at] = name
            return name

        name = visit(program, True)
        return options + ["--crate-name", name], order


def build(tree, compiler, out, programs, modes, jobs):
    """Returns how many builds failed."""
    os.makedirs(out)
    commands = []
    for program in programs:
        try:
            _, _, attributes = tree.target(program)
            options, crates = tree.arguments(program)
        except Exception as error:
            print("skipped %s:%s: %s" % (program[0], program[1], error))
            continue
        for mode in modes:
            if attributes.get("o3") and mode != "o3" or attributes.get("baseline") and mode != "baseline":
                continue
            stem = "%s+%s.%s" % (program[0].replace("/", "_"), program[1], mode)
            command = [compiler, "build", "--unproved", "--library-crates", LIBRARY_CRATES]
            command += MODES[mode] + options + ["--output", os.path.join(out, stem)] + crates
            commands.append((stem, command))

    def run(job):
        stem, command = job
        done = subprocess.run(command, cwd=tree.root, capture_output=True, text=True,
                              env=dict(os.environ, USER="build"))
        return stem, done

    with ThreadPoolExecutor(jobs) as pool:
        results = list(pool.map(run, commands))
    failed = [(stem, done) for stem, done in results if done.returncode != 0]
    print("%s: %d builds, %d failed" % (compiler, len(results), len(failed)))
    for stem, done in failed:
        lines = done.stderr.splitlines()
        errors = [line for line in lines if line.startswith("error")]
        print("failed %s: %s" % (stem, (errors or lines or [str(done.returncode)])[0][:200]))
    return len(failed)


def output(*command):
    return subprocess.run(command, capture_output=True, text=True, check=True).stdout


def routines(path):
    """Each routine's instructions, without the addresses that move when other code does.

    A target in a routine is that routine's name and the offset. A target outside all routines is its
    section and the offset. A routine ends where the size of its symbol says, so this leaves out the
    data after it."""
    sizes = {}
    for line in output("readelf", "-sW", path).splitlines():
        words = line.split()
        if len(words) > 7 and words[3] == "FUNC":
            sizes[int(words[1], 16)] = int(words[2], 0)
    sections = []
    for line in output("readelf", "-SW", path).splitlines():
        words = line.partition("]")[2].split()
        if len(words) > 4 and words[0].startswith(".") and int(words[2], 16):
            sections.append((int(words[2], 16), int(words[4], 16), words[0]))

    def target(comment):
        address, name = int(comment.group(1), 16), comment.group(2)
        if any(start <= address < start + max(size, 1) for start, size in sizes.items()):
            return "# " + name
        for start, size, section in sections:
            if start <= address < start + size:
                return "# <%s+0x%x>" % (section, address - start)
        return comment.group(0)

    found, current, end, is_data = {}, None, 0, False
    for line in output("objdump", "-d", "-z", "--show-raw-insn", path).splitlines():
        head = re.match(r"^([0-9a-f]+) <(.*)>:$", line)
        if head:
            start, current = int(head.group(1), 16), head.group(2)
            while current in found:
                current += "'"
            found[current] = []
            end = start + sizes[start] if sizes.get(start) else 1 << 62
            is_data = start not in sizes
            continue
        parts = line.split("\t")
        if current is None or len(parts) < 2 or not parts[0].strip():
            continue
        if int(parts[0].strip().rstrip(":"), 16) >= end:
            continue
        if is_data:
            # Constants before the first routine. Only their bytes count.
            found[current].extend(parts[1].split())
            continue
        size = len(parts[1].split())
        if len(parts) < 3:
            # The rest of a long instruction.
            if found[current]:
                found[current][-1][0] += size
            continue
        code = re.sub(r"-?0x[0-9a-f]+\(%rip\)", "D(%rip)", parts[2])
        code = re.sub(r"#\s+(?:0x)?([0-9a-f]+)\s+(<.*>)", target, code)
        code = re.sub(r"\b[0-9a-f]+ <", "<", code)
        found[current].append([size, code.strip()])
    return found


def data(path, scratch):
    """The table of loaded segments, and the bytes of the two sections of data."""
    headers = output("readelf", "-lW", path)
    found = {"segments": [line.split() for line in headers.splitlines() if line.strip().startswith("LOAD")]}
    for section in [".rodata", ".data"]:
        subprocess.run(["objcopy", "-O", "binary", "--only-section=" + section, path, scratch], check=True)
        with open(scratch, "rb") as handle:
            found[section] = handle.read()
    return found


def compare(a, b, scratch):
    """Prints what differs, and returns whether all routines are the same."""
    names_a, names_b = set(os.listdir(a)), set(os.listdir(b))
    for name in sorted(names_a ^ names_b):
        print("only from compiler %s: %s" % ("A" if name in names_a else "B", name))
    total = same = identical = 0
    parts, differ = {"segments": 0, ".rodata": 0, ".data": 0}, {}
    for name in sorted(names_a & names_b):
        left, right = os.path.join(a, name), os.path.join(b, name)
        total += 1
        with open(left, "rb") as one, open(right, "rb") as other:
            identical += one.read() == other.read()
        one, other = data(left, scratch), data(right, scratch)
        for part in parts:
            parts[part] += one[part] != other[part]
        x, y = routines(left), routines(right)
        if x == y:
            same += 1
            continue
        for routine in set(x) | set(y):
            if x.get(routine) != y.get(routine):
                how = "changed" if routine in x and routine in y else "only in A" if routine in x else "only in B"
                differ.setdefault((routine, how), []).append(name)
    print("%d executables compared, %d with the same code, %d identical files" % (total, same, identical))
    print("executables that differ in: " + ", ".join("%s %d" % it for it in parts.items()))
    for (routine, how), where in sorted(differ.items(), key=lambda it: (-len(it[1]), it[0])):
        print("%5d %-9s %s   e.g. %s" % (len(where), how, routine[:160], sorted(where)[0]))
    return total > 0 and same == total and not names_a ^ names_b


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("tree_a")
    parser.add_argument("compiler_a")
    parser.add_argument("tree_b")
    parser.add_argument("compiler_b")
    parser.add_argument("programs", nargs="*", metavar="PACKAGE:NAME",
                        help="default: the programs of tests/programs and examples/zlib in TREE_A")
    parser.add_argument("--modes", default="dev,baseline,o3", help="default: %(default)s")
    parser.add_argument("--jobs", type=int, default=4, help="builds at a time, default: %(default)s")
    parser.add_argument("--keep", metavar="DIR", help="writes the executables to DIR/a and DIR/b")
    args = parser.parse_args()

    modes = args.modes.split(",")
    trees = [Tree(args.tree_a), Tree(args.tree_b)]
    compilers = [os.path.abspath(args.compiler_a), os.path.abspath(args.compiler_b)]
    programs = [tuple(it.lstrip("/").split(":")) for it in args.programs] or list(trees[0].programs())
    with tempfile.TemporaryDirectory() as work:
        out = os.path.abspath(args.keep) if args.keep else work
        folders = [os.path.join(out, "a"), os.path.join(out, "b")]
        failed = [build(tree, compiler, folder, programs, modes, args.jobs)
                  for tree, compiler, folder in zip(trees, compilers, folders)]
        same = compare(folders[0], folders[1], os.path.join(work, "section"))
    sys.exit(0 if same and not any(failed) else 1)


if __name__ == "__main__":
    main()
