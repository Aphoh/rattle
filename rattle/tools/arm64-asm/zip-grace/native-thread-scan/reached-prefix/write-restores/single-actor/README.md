# One process thread at every modeled prefix

The native prefix theorem identifies every thread selected by the Linux
model as thread index 0 with tid 1. It also rules out reaching the low
32-bit clone and clone3 service numbers. The remaining saved-return-word
premise from the write and report restore replay applies.

This establishes the one-actor condition needed to omit inter-thread
instruction ordering within the executable in the modeled trace. Kernel
effects and scheduling still follow the Linux model.

Both stock kernels accepted 14,761 items and three named roots without
axioms. Run on a cluster CPU with the pinned tools on PATH.

    bash replay.sh /path/to/prepared/source
