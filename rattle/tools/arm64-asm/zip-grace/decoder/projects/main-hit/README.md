# Main Huffman hit selection in rt_f27

[Dispatch.execute](src/Dispatch.antt) starts at the block containing
MIR assignment 68 and the first halfword load setup at `0x420fac`.
It splits on the root symbol, then dispatches on the selected symbol.
Both the shared MIR execution and the linked ARM64 trace start before
either choice.

| Root symbol | Main hit at local 70 and SP+208 |
| --- | --- |
| Below 512 | Direct copy of the packed root at local 12 and SP+144 |
| 512 or above | Four-byte load at the table base plus `8192 + 64 * (symbol - 512) + 4 * ((bits / 2048) % 16)` |

[Run](src/Run.antt) handles the direct block exit or the secondary
load and resumes at assignment 77 and PC `0x421048`. The secondary
case records the read in shared access history. [Bridge](src/Bridge.antt)
proves that the selected fields agree and that the spill preserves
the live inputs. Both paths then [consume the hit](../consume/README.md).
Literal, end-of-block and reserved-symbol outcomes reach the switch at
`0x421744` with the corresponding MIR state after releasing storage 67.
A valid length instead reaches the distance-root lookup at `0x4211cc`.

For a successful far match, [Match.select](src/Match.antt) supplies the
main-entry witness for either choice. `Match.direct` and `Match.secondary`
take that witness and handle the respective distance choices. Their
results include the shared execution, the native path to `0x421714`,
the output size and the `copy_back` equality against the original
window. The match length uses the selected main entry and original
bit buffer.

## Entry assumptions

The root at local 12 and SP+144, raw buffer at local 59 and SP+168,
available count at local 60 and SP+176, input cursor at local 64 and
SP+184, output cursor at local 13 and X23, and table and output pointers
must agree. The shared computation is already inside storage 67. The
caller supplies the corresponding live local, intact frame, table view
and schema. The spill at SP+208 through SP+215 is private in addition
to the bit-consumption scratch. The linked case requires a row below
288 and a readable initialized selected cell in the range through
offset 26624. It reuses the table-shape witness from the distance proof.

The consumption count must be below 64 and at most the available bits.
Literal writes require the output permissions and separation from the
[previous proof](../literal/README.md). The successful far theorems also
retain the distance-table, static, slack and history conditions, with
run length above 32 and distance at least 32. The root and refill that
precede this entry, creation of storage 67, later parser iterations
and execution of the result switch remain open.

Run `sh main-hit/replay.sh` in the same bundle as the bit-consumption
proof. Use `--proof-only` when checking the captured ELF and MIR separately.
