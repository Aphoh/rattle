# Checker coverage

These counts use the two acceptance functions, `Table::new` and `Bits::fill_last`.
An item counts as checked after a replay proves its stated scope in both AnTT
kernels. They measure coverage within these fixtures. A general MIR
lowering rule also needs its own positive and negative tests before
it can count toward backend-wide coverage in issue #93.
The [native Grace fixtures](grace/fixtures.log) and [x10 rebuild fixtures](grace/fill-last-variant.log)
passed 17 of 17 per ELF.

| Measure | Checked | Evidence |
| --- | --- | --- |
| MIR forms | 23/23 | Within the two named function proofs. The `Bits::fill_last` memory replay starts with the modeled unread input block and checks the temporary stack allocations. |
| ABI obligations | 6/6 | The two named native paths, including both branch outcomes and their linked helper targets. |
| Runtime helper cases | 4/4 | RT-01 through RT-04 for the two named paths and their stated premises. |
| Fixed ELF obligations | 1/10 (10%) | ELF-01 in the Linux model. The proof bundle records partial coverage and explicit premises for the other modeled paths. |

See the [replay results](replay.log). The fixed ELF replay at checkpoint
74 also checked 101,881 kernel items and audited 431 named results.
These are counts of the replay and its selected audits.

## MIR forms

The denominator is the 23 rows below. Each row describes an obligation in the
captured optimized MIR of at least one acceptance function. Widths and variants
shown in one row all count as one item. A row needs a proof that covers all its
listed cases in the two acceptance functions. A proof for one fixed ELF can
satisfy the ELF track separately.

| ID | MIR form | Acceptance |
| --- | --- | --- |
| MIR-01 | Local assignment and copy | Follow written locals to their use and return. |
| MIR-02 | Scalar integer constants | Check u8, u16, u32, u64, i32, and usize literals. |
| MIR-03 | Scalar array repeat in `Table::new` | Check zero-valued u8, u16, and u32 arrays. |
| MIR-04 | Aggregate repeat in `Table::new` | Check four-byte entries and nested entry arrays. |
| MIR-05 | Aggregate construction | Check declared field positions and defined bytes. |
| MIR-06 | Aggregate extraction | Check slice and bit-reader fields. |
| MIR-07 | Scoped storage | Check allocation, access, and lifetime of MIR storage. |
| MIR-08 | Store of an aggregate | Check the written eight-byte array. |
| MIR-09 | Address-of projections | Check field and indexed byte addresses. |
| MIR-10 | Byte load | Check the read address and loaded value. |
| MIR-11 | Strict subtraction | Check usize and u64 bounds. |
| MIR-12 | Integer comparison | Check usize inequality and greater-than. |
| MIR-13 | Conditional branch | Check both copy paths and exclude the impossible panic path. |
| MIR-14 | Static pointer | Show that the panic static is irrelevant on all admitted paths. |
| MIR-15 | Call and unreachable | Prove that the panic call and unreachable instruction cannot execute. |
| MIR-16 | Bulk nonoverlapping copy | Check source, destination, length, permissions, and effects. |
| MIR-17 | Strict division | Check the u64 division and its bounds. |
| MIR-18 | Integer casts | Check each of the captured integer conversions. |
| MIR-19 | Strict minimum | Check the usize input and reservoir bound. |
| MIR-20 | Strict left shift | Check shift counts and results for u16, u32, and u64. |
| MIR-21 | Bitwise OR | Check results for u16, u32, and u64. |
| MIR-22 | Strict multiply and add | Check u64 multiply and u64 and usize addition. |
| MIR-23 | Return | Check the returned MIR value and its native representation. |

## ABI and runtime

The ABI denominator is six obligations for the internal Rattle calling convention.
The runtime denominator is four helper cases. They apply only to the named acceptance functions.

| ID | Obligation | Acceptance |
| --- | --- | --- |
| ABI-01 | `Table::new` stack guard and frame reservation | Check the linked prologue against an admitted writable stack. |
| ABI-02 | `Table::new` saved frame words | Check saved x29 and x30 at the generated slots. |
| ABI-03 | Indirect result slot | Trace x8 into the native result location and prove its defined bytes. |
| ABI-04 | Branch and call target | Check the linked target and each necessary branch outcome. |
| ABI-05 | `Table::new` return and frame restoration | Check the return address, SP, x29, and the x28 stack-limit register. |
| ABI-06 | Argument layout of `Bits::fill_last` | Check the native prefix given the captured caller frame, input pointer, length, and bit-reader state. |
| RT-01 | `Table::new` repeat calls | Check scalar and aggregate repeat against the linked helper. |
| RT-02 | `Table::new` copy calls | Check the stack and result copies and their footprints. |
| RT-03 | `Bits::fill_last` scratch repeat | Check the eight-byte zero-initialized scratch area. |
| RT-04 | `Bits::fill_last` conditional copy | Check the skip and the 1–7-byte copy to the scratch area. |

## Fixed ELF

The pinned ELF contains 83 linked ranges with post-rewrite MIR. The decoder
has 64 in its [static direct-call closure](decoder-closure.tsv). The count
follows direct calls and jumps between functions starting at `rt_f13`,
including edges that can be infeasible at runtime. Each count deduplicates aliases by
linked address and size. A full verifier receipt for one range counts only
after it proves entry to return or the documented non-returning behavior.

The process proof counts the following ten distinct obligations. Partial
replays remain evidence for their rows. [Fixed ELF proof and premises](../ZIP-PROOF.md)

| ID | Obligation | Acceptance |
| --- | --- | --- |
| ELF-01 | Load exact bytes | Check ELF parsing, executable bytes, and Grace page geometry. |
| ELF-02 | Start the linked process | Check launch data, stack, TLS, and entry to the program. |
| ELF-03 | Input and output | Check EOF, short reads, bad descriptors, and write failures. |
| ELF-04 | Runtime allocation | Compose the runtime along all admitted decoder paths. |
| ELF-05 | Stored blocks | Prove the arbitrary stored-block loop. |
| ELF-06 | Fixed Huffman blocks | Prove table setup and input-dependent decoding. |
| ELF-07 | Dynamic Huffman blocks | Prove table input, setup, and decoding. |
| ELF-08 | Trailer and errors | Check the checksum and corrupt and truncated streams. |
| ELF-09 | Thread exclusion | Rule out thread creation and reliance on inter-thread ordering. |
| ELF-10 | Process contract | Join launch, runtime, and decompression through exit. |

## Next coverage boundaries

- Vary an internal stack slot in `Bits::fill_last`. Rebuild with a
  shifted local address and replay the function theorem with unchanged
  semantic lemmas, including both outcomes of the copy branch.
- Vary linked addresses. Rebuild so a function entry and its helper targets
  move, then replay the same function proof using the new linked addresses.
- Close the fixed ELF caller premises. Instantiate the function theorem
  with the decoder's memory and its native call site, then use the returned
  state to continue the block loop.

## Complete MIR evidence for ELF-09

The exact producer accounts for 792 of 792 optimized MIR function
entries, including every item ID in the linked listing. Both kernels
check that no MIR body in the full quote can request thread creation.
This denominator is the combined size of the two optimizer units and
includes bodies outside the 83 linked ranges. The native boundary still
needs a whole-process match covering every attempted thread syscall.
ELF-09 remains partial. [Complete MIR capture](../zip-grace/complete-mir/README.md)

The native classifier proof checks both thread-creation syscall numbers
and all 23 native process-step constructors. The conditional theorem still
needs a process match at reachable thread-number SVC sites to close
ELF-09. [Native attempt replay](../zip-grace/fixture/native-thread-number-replay.log)

## Shared proof interfaces

Both targets can supply the processor-parameterized
`RattleFunction.Implements` contract and reuse the MIR call and return
rules. Each backend checks how its linked instructions, argument
registers, stack, and syscall convention meet those contracts. The
current x86 compiler's `IsCompiledFrom` theorem explicitly names x86-64.
The Arm executable proof needs the corresponding linked program result
over the Arm Linux model. Both results can feed the same Rattle-level
application contract. A custom assembly routine supplies a proof of its
own function contract.

For ELF-02, the launch match now extends through the first
`prlimit64` reply and checks the 16 bytes written into the modeled
stack. Remaining runtime startup and entry into the application keep
this row partial. [First limit reply replay](../zip-grace/fixture/grace-first-limit-reply-replay.log)
