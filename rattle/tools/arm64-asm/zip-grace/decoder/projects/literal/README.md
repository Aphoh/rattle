# Main-symbol split and literal output in rt_f27

[Dispatch.classify](src/Dispatch.antt) starts at MIR assignment 81
and native PC `0x421074`. It derives one of four outcomes from the
packed hit at local 70 and SP+208.

| Symbol | Result |
| --- | --- |
| 0–255 | One literal byte, next main-table hit, tag 0 at the switch |
| 256 | End of block, tag 1 at the switch |
| 257–285 | Entry to the distance root lookup at `0x4211cc` |
| 286–65535 | Reserved symbol, tag 2 at the switch |

For a literal, [Store](src/Store.antt) proves that the byte at the
output cursor receives the symbol. [Load](src/Load.antt) reads the
four-byte hit at the main table base plus `4 * (bits % 2048)`.
[Native](src/Native.antt) proves that this lookup sees the original
table and the result spills preserve the emitted byte. Execution
reaches `0x421744` with the cursor advanced by one and tag zero.

[Trace](src/Trace.antt) reduces the exact captured arm to the matching
one-byte store, four-byte load and release of storage 67.
[Run](src/Run.antt) performs these operations in shared memory and
tracks their access history. [Dispatch.literal](src/Dispatch.antt)
pairs the resulting byte, locals 89–94 and their machine slots.
Both ordinary exits reuse the [non-literal guard paths](../guards/README.md).

[Match.direct and Match.secondary](src/Match.antt) also start at
`0x421074` and compose the successful far match through `0x421714`,
including the shared join and the native `copy_back` equality. They
retain the earlier far-match conditions on the table, decoded length,
distance, history, stack, output window and access rights.

## Entry assumptions

The thread begins at the captured conditional and its storage continuation.
Local 70 agrees with the packed hit. The saved buffer, bit count, input
position and output cursor agree with the corresponding machine values.
Storage 67 has a live local block and matching layout. The classifier
takes the error type, table schema and live view, plus the table and
output pointers. The literal path uses a writable output byte outside
the stack and main table and above the executable, a nonwrapping cursor
increment, a readable main table and a distinct writable output block
covering the destination. The individual non-literal theorems require
no writable literal destination.

The prior bit-consumption step and construction of these entry facts are
outside this overlay. Execution of the switch and later parser iterations
remain separate. Run `sh literal/replay.sh` in the same bundle as the
guard proofs. Use `--proof-only` when checking the ELF and MIR separately.
