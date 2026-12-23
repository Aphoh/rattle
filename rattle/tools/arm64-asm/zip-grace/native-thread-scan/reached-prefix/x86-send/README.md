# Linked Linux x86 waiting-read send and the shared frame rule

This overlay applies the published `send.tar.gz` patch verbatim, to a private
copy of RattleThreads. It reuses the page-width checkpoint's
`linked_on_reach_at` and `linked_premises_at`. The new root
`X86HeldSend.Waiting.linked_read_single_send` pairs the existing Linux/x86
marshaled `read` transition with
`RattleThreads.Proofs.Steps.Transfers.follows_send_with_memory`.

The native step has the usual pinned buffers and a Linux request event for
`Sysno.read`. It starts at the Linux scene's `holding sent` phase and moves
one caller to `asking sent`. The equality in the new theorem proves the
native transition's middle-process endpoint is exactly the process indexed
by the shared send proof. The latter supplies the actual refinement step,
the ghost local-memory records before and after, and a `MayBecome` witness
with the common `same_stack_blocks` and `same_private_bytes` projections.
There is no separate x86 frame law. In the old Linux proof bodies only the
visibility and unfoldability of the two reused declarations changed in the
private overlay.

The shared x86 ELF theorem in the former checkpoint
(`/scratch/zip-shared-mmap/x86-executable-replay.raw`) is generic over
the x86 host, file and loader evidence. The compiler runtime's
`Theorem.Core.backed_is_executable` also takes mapped code-backing evidence.
The repository has a concrete x86 test in `linux/tests/lemmas/Hanging.antt`.
Its ELF executes the instruction bytes
`48 89 e6 b2 02 0f 05 b8 e7 00 00 00 0f 05`, which implement
`read(0, rsp, 2); exit_group(0)` under the test launch. The existing
interpreter proof shows it can wait for its read reply and that a fair run
must eventually receive the reply under the stated assumption. The
`Tiny.meets_the_premises` linked ELF test is a different file, based on signal
setup, and provides no linked read for this fixture.

## Missing witness for concrete linked-byte acceptance

The paired root is checked for a linked x86 build that supplies
`IsLinkedAt build mapping.page_bytes`, a Linux `IsMarshaled` read witness
and `Sees` evidence of the held caller. For the concrete reader, the
missing evidence is a common linked source/load interpretation of those
bytes and the resulting reached
`CoreAt (linked_premises_at mapping (linked_on_reach_at linked)) mapping
now.process tags delays ghost` at the same Linux scene as
`Sees caller.slot (during setup caller (holding sent) calm drained known).local now`.
The raw x86 test's reachability and the generic linked theorem do
not produce that joint witness. The paired root therefore verifies adapter
reuse and exact endpoint equality, with the concrete native-byte read tested
separately.

## Replay

With `antt`, `antt-core` and `export-closure` on PATH:

```sh
./replay.sh /path/to/prepared/source /path/to/send.tar.gz /path/to/new-output
```

The script verifies the exact send archive and source basis hashes. It
checks a private proof project and runs both stock kernels on the named roots.
Replays require the prepared AnTT source mounts and the pinned source
snapshot. No Rattle compiler rebuild is needed.

`run-reader.py` reconstructs the canonical test bytes with the existing
`Run.elf_with` ELF layout. A cluster x86-64 execution observed Linux
blocking in `read(fd=0,count=2)` at the expected saved instruction pointer
`0x40007f`, then exiting with status 0 after two bytes were written to stdin.
This hardware receipt is separate from both the model and linked adapter
proof. See `native-hardware.log`.

Both stock kernels passed the eight named roots, checking 44,679 items across
924 modules, with native evaluation used in 27,329 items and no axioms for
any root. An independently reconstructed replay produced the same full
object manifest. The shared send statement hash matches the published
send-only replay.
