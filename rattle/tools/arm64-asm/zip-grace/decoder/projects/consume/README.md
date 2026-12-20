# Main hit bit consumption in rt_f27

[Dispatch.classify](src/Dispatch.antt) starts at MIR assignment 77 and
native PC `0x421048`. It composes the bit-buffer update with the
[four-way symbol split](../literal/README.md). The literal result includes
a single native execution from that earlier entry to `0x421744`.
The other cases provide the native prefix and the corresponding composed
guard results, including the shared exit or distance-lookup continuation.

[Native](src/Native.antt) checks the eleven instructions up to
`0x421074`. They load the count byte at SP+210, shift the buffer at
SP+168 and subtract the count from the available bits at SP+176.
[Scalar](src/Scalar.antt) derives the new locals 79 and 80 and their
agreement with SP+216 and SP+224. Both models use the same count from
the packed entry, including the zero-count case. The caller supplies a
count below 64 and at most the number of available bits.

[Match.direct and Match.secondary](src/Match.antt) extend both successful
far paths through the new prefix. Each result includes the earlier native
execution through the join at `0x421714`, the shared path, the size
and the `copy_back` equality against the window at `0x421048`.

## Entry assumptions

The earlier caller supplies the main hit in local 70 and SP+208, the raw
buffer and available count in locals 59 and 60, and the saved input and
output cursors. SP+216 through SP+231 are private scratch for the new
spills. [Dispatch.view](src/Dispatch.antt) preserves the shared table
view across both writes. The caller still supplies the branch-specific
access, shape, history and storage facts of the literal and match paths.
Distance-table cell and decoded-distance conditions use the computed
post-shift state. Its buffer and remaining bit count are derived here.

The main-table selection that supplies local 70 and the earlier refill
remain open. Run `sh consume/replay.sh` in the same bundle as the
literal proof. Use `--proof-only` when checking ELF and MIR separately.
