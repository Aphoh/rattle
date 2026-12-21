# Fixed Grace optimizer evidence

Run `bash zip-grace/optimizer/reproduce.sh /path/to/grace-pr27/source.tgz` with the same pinned Linux x86-64 tools as `complete-mir`. This layers test-only dumps onto the existing capture. `zip-grace/replay.sh` prepares the AnTT input with `optimizer/prepare.py`. The linked ELF and the ordinary emitter remain untouched.

## Inputs and evidence

The producer uses the recorded 21 ordered RTB files and PR27 `tools/arm64-asm/src/whole.rt`. Its pre-optimization unit is exactly what `optimize` passes to `apply::apply`, after `Bodies::program` and selection of definitions with source. The test dumps that unit and the actual rewrite's reads, declarations, mentions, changes and exposures. Pinned compiler execution, RTB decoding, root selection, quoting, serialization and source-to-artifact provenance remain trusted. The producer does not execute an AnTT proof of the compiler.

| Obligation | Checked coverage | Method |
|---|---|---|
| Repeat production | 7/7 files | Compare the three new captures and the existing optimized MIR, MIR terms, item ledger and assembly. Assembly SHA-256 is `83671681842b8b74676a7c4c2e758a5beb84853826e6dfe92ee2d37e725d54cb`. |
| Read and result tables | 581 reads, 1 mentioned ID, 2,007 declarations, 0 exposures | Hash-checked listings. Check source-read membership, declarations, unique function IDs and the exact order of both output units. |
| Whole table | 603 input functions, 792 output functions | `Rows.same_rows` computes the 635 changed functions followed by the 157 retained rows. `Rows.unchanged` proves all other function lookups agree. `Rows.same_rest` checks equality of all other program fields, including declarations and statics. |
| Program-side no-spawn check | 603/603 source bodies | `Result.original_units_checked` evaluates the existing syntactic checker. The earlier post-optimization check covers 792/792. |
| Per-row derivation | 1/635 changed functions | `Drop.derived_drop` proves `CopiesAt` and `Derived` between the exact source and target of `lean_inflate::tables::Tables::impl-Drop::drop`, ID `0x8817c602afe2695b`. The MIR rewrite removes eight unused locals. |
| Single replacement | 1/1 selected replacement | `Single.drop_preserves` uses `RattleMirOptimizer.Proofs.Optimized.optimizing_composes` for the real input program with that one replacement. Given initial safety it preserves safety and reflects allowed behaviors. No per-row proof premises remain here. |
| Whole-program composition | Conditional | `Result.optimized_mir_preserves` applies the same optimizer theorem to both exact tables, fixed main `0x99f2443abf5b7e5b`, return type u8, max type depth 128, Linux system calls, and the shared 64-bit MIR target convention used by `Arm64Refinement.Convention.aarch64_linux`. It requires initial safety for the chosen runtime configuration and the remaining row evidence. |

## Missing proof objects

Of the 635 changed IDs, 446 replace originals and 189 are fresh. `Result.Remaining` still requires the target lookup and a `RattleMirOptimizer.Optimized.Derived` derivation for each of 445 other replacements and 189 new rows, with one consistent candidate instance mapping. The selection function filters the candidates to fresh changed IDs. The exact initial and optimized program definitions, unchanged rows, no foreign code and the drop row are already supplied.

The ordinary optimizer contracts can supply this evidence when instantiated on the actual run. The relevant path is `compiler/backend/passes/optimize/src/waves.rt` (`rewrite` ensures `IsRewrite`) and `optimize/apply/src/lib.rt` (`apply` on success ensures `Applies`). In `compiler/backend/build/theory/lemmas/Joining.antt`, `Rattle.rewrite_theory.specs.Lemmas.Joining.passes nothing` turns the run proofs and application proof into `AreDerived`. Its downstream x86 executable theorem is unnecessary here.

The runtime `Rewrite` record omits both the instance-origin map and `IsRewrite.within`'s change derivations. The structural producer receipt cannot supply those proofs. A replayable route is to export the applied `passes` result as a closed AnTT declaration with its dependency objects, transported onto the two exact quoted tables. Another route exports a candidate map plus closed `Remaining` proof indexed by the same tables. The acceptance test is to instantiate the whole-table composition without either remaining proof premise, recheck the declaration in both kernels with no extra axioms, and rerun the seven producer comparisons. Altering just the source return constant of item 589 should reject `copies_drop` before the successful replay is restored.

This checks MIR semantics only. The projection onto ARM64 instance selection, the native function and runtime checks, the native launch simulation, and universal thread exclusion remain separate obligations.
