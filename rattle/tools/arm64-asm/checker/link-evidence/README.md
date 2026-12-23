# Retaining x86 linking evidence

The existing x86 build theorem already constructs `IsLinkedAt` for
each validated load. `LinkedFile` retains that callback together with
the ELF loading, code permissions and locals evidence. The compiler's
existing executable theorem uses the same inputs and projects that
record through `linked_is_executable`. Both paths use the same file and
declared MIR instances.

The replay compares the old theorem statements before and after the
refactor. It also checks the new typed producer and the projection
through both stock kernels. This is the generic x86 linker boundary.
Instantiating it for the verified Cat output requires that build's
actual objects, choices, relocations and modeled held-read state.

## Replay

Run `bash rattle/bootstrap/mounts/generate.sh` in clean checkouts before
and after this change. The original checkout is
`611dd904c1b0cd099a2f96b6667cbb71500abda9`. The generator uses that
checkout's x86 model and Linux call-table locks.

With the pinned `antt`, `antt-core`, and `export-closure` on PATH, run
on Linux cluster CPUs.

    bash replay.sh /path/to/original /path/to/current /path/to/new-output

The first three statement hashes must agree. Each named theorem must
report `axioms: none`. `receipt.sha256` pins the original lock and tool
inputs. `baseline.log` and `current.log` record the checked statements.
