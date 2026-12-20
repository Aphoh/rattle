# Near matches in the pinned output::repeat MIR

[Denotation.single](src/Denotation.antt) reduces the whole quoted
`rt_f26` call for a positive run no longer than its distance. The
computed tree contains two reservations, one [memory segment](src/Segment.antt),
a back edge and a return of `end + run`.
[Denotation.all_near](src/Denotation.antt) covers every run, including
zero, with `1 < distance < 32` and `end + run + 32 < 2^64`.
It uses the [same stride growth](../near/src/Advance.antt) as the
instruction proof. Each iteration retains the real MIR subtraction,
window projection, four storage scopes, 32-byte load and store. These
operations can fault. The equalities preserve faults and the ordering of
all effects. They require the stated context, layout and argument checks.

[Adapter](src/Adapter.antt) connects this computation to the linked
instruction proof. Given the source configuration and ABI entry, it takes
the frame and table reservation steps and composes with
[Finish.finish](../one-ref/src/Finish.antt). Both `short` and `near` require
`MemoryGoal`. This premise asks for a shared-model execution of the
remaining memory segments reaching `Ready`, including the access history
and agreement of all visible bytes with the native result. In particular
a short run may overwrite padding through the end of a 32-byte store.
The current theorems leave this premise open. They do not establish
unconditional positive-run simulation or full `Implements`.

The [decoder replay](../../README.md) stages the exact-access variant,
checks the quotation against the pinned MIR and source contract, and
replays both kernels.
Use `--proof-only` when running the external checks separately.
A clean replay checked 945 modules and 61,749 items. Replacing the
stride operand in the quoted cursor update with the cursor itself makes
`Segment.exact` fail.
