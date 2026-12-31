# Evidence for the AArch64 models

The end theorem is about a model of the processor and of Linux. AnTT checks the proof. It cannot check that the model agrees with a real machine, so this table gives the evidence for each part.

| Part of the model | Source | Evidence |
|---|---|---|
| Instructions of one thread | [`arm64-model/antt`](../../../../arm64-model/antt/README.md), a translation of DeepMind's A64 model | AnTT checks results of decode and execution tests against that model, and tests of floats. The model agrees with [recordings of real processors](../../../../arm64-model/test/hardware/README.md). |
| Memory order between threads | [`refinement/threads`](../refinement/threads/src/Machine.antt), our own design | [A comparison with the model of Arm](#the-memory-order) on small programs |
| Linux | [`linux/specs/Machine.antt`](linux/specs/Machine.antt), with the kernel model of x86-64, which follows Linux 6.18 | [A comparison with real kernels](linux/conformance/README.md), call by call: Linux 6.12 with pages of 64 KiB on a Grace machine, and Linux 6.18 with pages of 4 KiB on an emulated processor |

[The program tests](#program-tests) exercise all parts together, but they do not prove any part.

These items are not checked:

- **The memory order against the official model of Arm for all programs.** No proof connects the two.
- **Accesses of different sizes that overlap.** The comparison of the memory order uses one size and two addresses.
- **The kernel and the memory order together.** `herd7` has no model of Linux.
- **Linux with pages of 4 KiB on a real AArch64 processor.** The comparison of this page size uses an emulated processor.
- **Calls that need threads, signals from other processes and calls that block for a long time.** The comparison with Linux does not test them.

## The memory order

[`refinement/threads/litmus`](../refinement/threads/litmus) compares the thread machine with the memory model that Arm publishes. The tool `herd7` gives all results that Arm allows for a small program. `generate.py` finds a run of the machine for each result, and AnTT checks that run. If the machine does not have a result, `generate.py` finds a run to a race, and AnTT checks that run.

The programs use plain loads and stores, `LDAR`, `STLR`, `SWPAL`, `LDADDAL` and `CASAL`. Our code has no other kind of access to memory that threads share.

The commands need `herd7`, `antt` and Python. The variable `JOBS` sets the number of processes. Run them from `rattle/compiler/backend/refinement/threads/litmus`:

```sh
python3 generate.py herd7 40 440              # 17,600 programs of two or three threads
python3 generate.py herd7 --race-free 100000
```

The two commands took 30 minutes with `JOBS=14`. The first command takes these programs:

- each program of two threads, with two operations each, that uses both addresses (8,477 programs). Programs that differ only in the names of the addresses or in the order of the threads count one time.
- 16 programs that we selected
- 9,107 random programs of two or three threads

It gave these numbers with `herd7` 7.59:

| Item | Number |
|---|---|
| Programs compared | 17,456 |
| Results that AnTT proved for the machine | 81,027 |
| Results that only Arm has | 370, in 204 programs |
| Programs of those 204 for which AnTT proved a race | 204 |
| Programs without a race | 5,612 |
| Programs without a race that have a missing result | 0 |

The second command takes programs without a race, each with a plain load and a plain store in each thread. It compared 100,000 of them. Arm and the machine gave the same results for each.

The script skips a program if `herd7` needs more than 30 seconds: 144 programs of the first command and none of the second. So the numbers depend on the speed of the computer.

The library `litmus` has 40 programs that `generate.py herd7 1 40 src` wrote, so each build repeats a small part of the first comparison.

## Program tests

A `program_test` can build and run its program for AArch64: a dev build, and a build with `-O3` as one program. The setting `RATTLE_AARCH64_TESTS` adds these tests to each proved `program_test` that has no foreign code, `loopback`, `processor`, `o3` or `baseline`. [`aarch64_failures.bzl`](../../../tests/aarch64_failures.bzl) lists the programs that are known to fail, with a reason for each.

Run this command from `rattle/`. It runs the tests and compares the results with the list:

```sh
tests/aarch64.sh --define checked=off --test_env=RATTLE_EMULATOR=/usr/bin/qemu-aarch64-static
```

The command fails in these cases:

- A test fails that is not on the list.
- A test on the list passes.
- A program that the list gives as not built does build.
- The list names a program that has no test.

A test of a listed program passes while its run fails, and its log gives the reason. The tags `known_failure` and `does_not_build` mark these tests. An x86-64 machine needs the emulator in `RATTLE_EMULATOR`. On an AArch64 machine, do not set that variable. There, the tests that fail only under `qemu-aarch64` must pass.

The setting does not add tests for the interpreter, for `rattle_test` crates or for the compiler's own crates.

On 2026-12-29, the results under `qemu-aarch64` 7.2 were:

| Result | Tests |
|---|---|
| Pass | 1,508 |
| No build: x86-64 machine code in an `asm fn` | 16 |
| No build: `poll` or `select`, which AArch64 Linux does not have | 4 |
| No build: a refutation in `tests/programs/cp` lays out `struct stat` as x86-64 does | 2 |
| No build: `large::main` has too much code for a program of 2 GiB or more | 2 |
| Fail: a limit on address space also counts the memory of qemu | 6 |
| Fail: qemu refuses `dup3` if the upper half of the flags register is not zero | 6 |
| Fail: qemu does not have `preadv2` or `epoll_pwait2` | 4 |
| All | 1,548 |

On an AArch64 machine with pages of 64 KiB, all 1,524 tests that build passed.

To run a test on an AArch64 machine, copy `NAME_test.sh` and `NAME_test.sh.runfiles` from `bazel-bin`, and follow the links as you copy. Then run this command in `NAME_test.sh.runfiles/_main`:

```sh
TEST_TMPDIR=$(mktemp -d) sh ../../NAME_test.sh
```
