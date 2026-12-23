Part of #91 and related to #1 and #8.

Build a reusable checker from optimized Rattle MIR to linked AArch64 ELF bytes. Use the existing MIR, AnTT instruction model, refinement, and runtime contracts.

## What exists

Both kernels check the fixed `Table::new` ELF path against the captured MIR result. The proof covers each defined byte of the result. It uses the saved frame and writable caller result slot as premises. Its native lemmas name specific registers, stack offsets, and instruction addresses. The current add fixture checks one linked instruction sequence. It also proves agreement with the MIR wrapping-add operator. [Fixed proof](https://github.com/Aphoh/rattle/blob/05e8fd5903b7bcf75b367b2a5c4ca7a025bbc903/rattle/tools/arm64-asm/ZIP-PROOF.md), [add fixture](https://github.com/Aphoh/rattle/blob/arm64-codegen/rattle/tools/arm64-asm/verify/README.md)

## First checker checkpoint

Both AnTT kernels accepted the same `Table::new` proof on the original ELF and on a native rebuild with a different frame register and 16 extra stack bytes. The generated frame data is checked against the actual linked instructions. The proof connects entry to return and every defined result byte to the captured MIR, given the caller's stack, output slot, return address, and loaded text. Redirecting the first `__rt_repeat` call to `__rt_copy` was rejected. [Reproduction and premises](https://github.com/Aphoh/rattle/blob/9e04f9fd41b9f9ca17c258e29af56a1cc3e7e946/rattle/tools/arm64-asm/checker/README.md), [kernel checks](https://github.com/Aphoh/rattle/blob/9e04f9fd41b9f9ca17c258e29af56a1cc3e7e946/rattle/tools/arm64-asm/checker/replay.log)

Both kernels now connect the captured `Bits::fill_last` MIR denotation to the linked function's return and all 24 bytes of its result. The proof checks both copy outcomes and the Rattle memory operations from the modeled unread input block through freeing the four temporary stack blocks. It exposes the frame and table reservations for the decoder caller. The same proof replays after switching x9 to x10 in both linked condition tests. [Proof, premises, and reproduction](https://github.com/Aphoh/rattle/blob/0c5ff090e24a65606d03f06bfb1a4c1c2905fa21/rattle/tools/arm64-asm/checker/README.md), [clean kernel replays](https://github.com/Aphoh/rattle/blob/0c5ff090e24a65606d03f06bfb1a4c1c2905fa21/rattle/tools/arm64-asm/checker/replay.log)

Both `Table::new` ELFs replayed 78,013 items and three named checks per ELF from clean caches. Both `Bits::fill_last` ELFs replayed 78,065 items and six named checks per ELF from clean caches. The named checks have no extra axioms. AnTT rejected a redirected repeat call, a return replaced with a trap, and an incorrect generated frame size.

All three ELFs passed all 17 independent Grace fixtures with 64 KiB pages. Each reached the skip path and the six-byte copy path on the same valid input. [Branch trace](https://github.com/Aphoh/rattle/blob/0c5ff090e24a65606d03f06bfb1a4c1c2905fa21/rattle/tools/arm64-asm/checker/grace/fill-last-branches.log), [x10 build fixtures](https://github.com/Aphoh/rattle/blob/0c5ff090e24a65606d03f06bfb1a4c1c2905fa21/rattle/tools/arm64-asm/checker/grace/fill-last-variant.log)

The two fixture proofs cover 23/23 tracked MIR forms, 6/6 native ABI obligations, and 4/4 helper cases with their recorded premises. The fixed ELF has 1/10 complete process obligations. The report defines these denominators and the open acceptance tests. [Coverage](https://github.com/Aphoh/rattle/blob/0c5ff090e24a65606d03f06bfb1a4c1c2905fa21/rattle/tools/arm64-asm/checker/COVERAGE.md)

## Tasks and acceptance

- [x] Produce fixture certificates from the captured MIR, compiler layout data, and final ELF. Check the linked bytes and actual MIR denotations in AnTT.
- [x] Check `Table::new` from entry to return. Reuse the result encoding and the proved copy and repeat helpers. Check the frame, return slot, defined bytes, and footprint. Record any padding and stack premises.
- [x] Rebuild `Table::new` with a change to register assignment or stack layout. Require a measurable change in the ELF and its layout. Regenerate the certificate and run both kernels with no change to the function proof.
- [x] Check the linked `Bits::fill_last` function, its copy branches, and both helper calls. Check the result fields. Run both branch outcomes on Grace and replay after changing the condition register.
- [x] Prove the quoted `Bits::fill_last` MIR result and memory effects in the standalone input-block model. Connect the native result to that denotation and replay the combined theorem on the original and x10 builds.
- [ ] Add manual lemmas for gaps in instruction semantics, ABI transitions, or helper contracts. Make the checker report unsupported cases with a MIR block, ELF address, or unresolved premise.
- [x] Change one linked instruction, the direct call target, and one certificate fact in separate negative tests. Require the certificate replay to reject each change.
- [x] Use the incremental AnTT build during development. Run both kernels from a clean cache for each published acceptance case. Require no holes or extra axioms in the accepted results.

- [ ] Generalize the checker to a rebuilt internal stack layout or relocated code. Require the same function proof to replay with new frame slots or new function and helper addresses.
- [ ] Lift the standalone input block and reservation checks into the decoder caller. Continue the fixed ELF block-loop proof in #94.

## Coverage

| Measure | Denominator | Count an item when |
| --- | --- | --- |
| MIR | The operation forms in the supported-subset inventory. Give width, overflow mode, or representation its own row when it changes the proof rule. | A positive replay reaches the generic rule and a negative test rejects a wrong result. |
| ABI | The named call, return, stack, and layout obligations in that inventory. Give each calling convention its own rows. | A replay proves the obligation for the declared convention and checks the linked location. |
| Runtime | The named helper and outcome pairs in the inventory. | A replay checks the linked call against the outcome contract, including its memory effects. |

Start with the operations and contracts that the two acceptance functions reach. Add each unsupported operation seen in those functions to the inventory. Record explicit premises and link each row to the replay. Report each count separately from the native regression checklist in #1.

The [fixed Grace ELF track](https://github.com/Aphoh/rattle/issues/94) composes the decompressor proof and keeps the native acceptance fixtures.




