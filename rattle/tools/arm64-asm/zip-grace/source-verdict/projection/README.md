# Lean-zip verdict and captured MIR projection

Both stock AnTT kernels checked 103,691 items and all 14 named roots
without axioms. The proof uses the original sealed Program.theorem and
Program.whole_releases from the 27 ordered quote layers. For a Linux input
satisfying are_possible, original_at_input yields IsSafe and
UsesWholeMappings for the original linked source.

The proof checks the exact main function, all 54 statics in verdict order,
and all four item-table lookups at 657 selected IDs. These are 557
functions, 60 types, 37 implementations, and 3 thread-local declarations.
actual_prunes checks that the original source can be pruned to the
captured item dictionaries with the verdict's static list.

The model uses Rattle's x86_64 MIR target, which the ARM emitter also
uses for this build. Applying pruning and vacating to derive safety and
whole releases of the program emitted on Grace, checking the native
execution, and independently excluding thread creation are further steps.

## Replay

Follow the parent source-verdict instructions to obtain its exact
objects-closure directory. Use format-98 stock antt-core. With that tool
on PATH or named by ANTT_CORE, run the projection replay on an amd64
cluster CPU.

```sh
bash replay.sh /path/to/source-verdict-output/objects-closure
```

The closure update supplies 45 additional modules and the existing
RattleMachine.Machine module expanded by one definition. The script checks
every original and combined module against the recorded checksums before
passing the generated proof to the stock kernels. The Python generator
supplies proof terms and leaves all item equality and reachability checking
to AnTT. The step limit is 500 million per task.

The generated core SHA-256 is
8133fc21f42dcb4c1f841cb4564ab6e2e34f78ac38e0f986dc9c093437381fe3.
The stock tool hash and raw replay SHA-256 are in replay.log. The frozen
native executable is covered by the separate Grace replay.
