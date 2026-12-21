# Lean-zip on Grace proof checkpoint

See [the goal and fixture build commands](../ZIP-PROOF.md). This checkpoint
replays parts of the proof against a fixed ELF and Linux with 64 KiB pages.
The decompression theorem linking the final executable to the source contract
is open.

The source tree for replay is PR 30 at
`f644f3109dd059de8dd965918546791756263133`. Use a **disposable copy** of
that tree on Linux, with Bash, GNU coreutils, patch, Python 3.10 or newer,
and the pinned release's `antt` and `antt-core` on PATH. Supply the unmodified
lean-zip ELF built from PR 27 at `b3806850475bd52761ae1f4e90bbd15cf5a31f4a`.
The script checks its SHA-256 before it generates the AnTT byte model. It then
applies the combined refinement patch, regenerates the ordinary Rattle proof
mounts, and checks the projects incrementally in one fresh cache before
replaying that cache with both kernels.

```sh
sh replay.sh /path/to/disposable-pr30-source /path/to/decompress
```

Use `--prepare-only` before the two arguments to stop after preparing
the source and its proof mounts for the [function checker](../checker/).
The default replay uses a fresh cache. Set `ANTT_CACHE_DIR` to an absolute
path to reuse proof elaboration across edits. Set `ANTT_JOBS` to change
the number of AnTT workers. Both kernels check the resulting cache.

The Linux x86-64 replay tools came from `rattle-3237c1496`.

| Tool | SHA-256 |
|---|---|
| `rattle` | `f33002fbf311d44a0c1d4df229dbcbed5bdb06e401a992fb12f615fdc35747e0` |
| `antt` | `d0c5009a2caf3a12c0257a93821281ee17e197efe77560d6b2658cbfbcccb6fe` |
| `antt-core` | `7709d3742e266f46716e9cf932f2281bdfcc743c7c82d41d82c4ab55b2328a17` |

- `refinement` checks the shared stdin request and reply simulation and the
  page-aware mapping simulation for `mmap`, `munmap` and `mremap`. The individual
  theorems have explicit host classification, ownership and resume premises.
- `stack-probe.patch` adds the native process step for the single-threaded
  64 KiB stack probe and checks its simulation. The simulation has explicit
  premises for the native stack layout and the shared stack claim.
- `extended-register-symbolic-proof.patch` checks the accumulator and
  memory effects of the AArch64 extended-register add and subtract
  forms used for stack offsets in the table constructor.
- `spanning-probe.patch` admits a 64 KiB probe whose eight-byte read crosses
  a page boundary if the full read succeeds after growth. It checks the
  executable runner and the process relation, and preserves the 4 KiB rule.
- `zip-argtail-check` checks a native modeled startup path from every accepted
  launch through `__rt_arguments` to entry of `__rt_find_tls` at `0x410258`.
  It covers empty and nonempty argument and environment vectors and checks
  the stored auxiliary-vector pointer and environment end pointer.
- `zip-argv-memory-check` checks the two relocated pointers at `0x460050` and
  `0x460058` as concrete memory reads after the linked stores.
- `zip-tls-connect-check` checks a modeled path from every accepted launch
  that walks the loader's auxiliary vector, finds the pinned ELF's TLS header,
  and installs `TPIDR_EL0 = 0x47eff0`. Its final PC is `0x410028`, where `_start`
  calls the main stack-limit routine.
- `zip-limit-main-check` continues that path through the second `prlimit64`,
  `sysinfo`, and the relocated stack sizing code to the probe loop at
  `0x4105dc`. It proves the saved-frame values, the unmapped gap, and a bound
  on the computed stack reservation. It covers every modeled 112-byte
  `sysinfo` reply. When the checked stack-size comparison takes the probe
  branch, `reaches_probe` follows the actual instructions to the syscall.
- `zip-startup-return-check` continues a launch through the first successful
  growth probe and restores the call frame at `_start` address `0x41002c`.
  The stack comparison, lowest mapping address, and Linux soft-limit checks
  are explicit premises. The theorem preserves code and the read-only
  signal action data used by the next call.
- `zip-launch-main-check` composes the launch and successful growth path
  with the linked SIGPIPE syscall. It reaches `__rt_main` at `0x410dd0`
  with the restored launch SP, initialized TLS, and link register
  `0x410034`, and fetches its first stack instruction.
- `zip-probe-retry-check` checks the linked `EFAULT` loop, its capped
  halving rule, and the `BRK` endpoint. The relational refusal requires
  an unreadable probe. In the executable runner, the growth attempt
  also needs to fail for the refusal to be selected.
- `zip-retry-compose-check` derives unreadability from the launch gap
  and follows the growth-limit policy through at most seven refusals
  to `__rt_main` or the linked `BRK` in the relational model.
- `zip-process-early-prefix-check` composes Linux process steps from
  `startProcess` through the bounded probe loop and SIGPIPE setup to
  `__rt_main` or `SIGTRAP`. With stack headroom the successful
  execution continues to the first allocator. Its build script
  regenerates the startup proofs with syscall dispatch evidence.
- `zip-main-first-call-check` follows the actual `__rt_main` stack
  prologue to the first allocator call, given writable stack and
  sufficient headroom. It checks the callee, typed MIR arguments,
  and native values at the linked entry.
- `zip-launch-first-call-check` derives the main frame's permissions
  from the original stack mapping. It follows an admitted first-growth
  launch to the first allocator call with explicit stack-limit headroom.
- `zip-main-mir-prefix-check` checks the captured MIR reservations,
  three stack allocations, a static lookup, and the pending allocator
  call. It matches the source addresses to the native frame and takes
  explicit context, source memory, and layout premises. Its process
  theorem reaches that same call from `startProcess` on the successful
  stack path and pairs the actual allocator entry with the MIR invocation.
- `zip-first-allocator-check` starts with a zeroed allocator cache from the
  loader. It follows 32 acquire-release exchanges across slots 16–31,
  preserves each slot's zero value, restores the saved link word and
  caller registers, and returns null at `0x410e38`.
- `zip-allocator-mir-check` runs the exact captured MIR for that
  invocation in the shared one-thread machine with the KEPT static
  initialized by its loader. The source audit checks all 32 lookups
  and 32 acquire-release swaps. The paired theorem matches the slot
  addresses, null return, and empty-cache state to the native path.
- `zip-after-first-allocator-check` follows the process to the linked
  `kept::keep` call with arguments null and 524288. Given a
  `keep` return preserving two caller slots, it checks the path that
  enters the allocator's mapping call with the original heap pointer.
- `zip-null-keep-check` proves that actual null `keep` call and return.
  It derives the two zeroed cache control words from the loaded ELF,
  checks the zero-to-zero comparisons and swaps, and composes the native
  process trace to `Heaps::map` with explicit stack headroom.
- `zip-keep-bridge-check` pairs that native return with the captured
  single-threaded MIR execution. It checks the zero control words at
  entry and return, and the unchanged candidate slots.
- `zip-map-bridge-check` pairs the first pending source `map_pages`
  operation with Linux `mmap` at the linked `svc` instruction. Both
  request lengths equal sixteen Grace pages. The adjacent native and
  shared-model proofs cover success at a free address and ENOMEM.
- `zip-map-success-bridge-check` follows a successful mapping reply at
  the modeled free address `0x600000` through the allocator's actual
  return. It pairs both header words and the returned pointer
  `0x600040` with the captured MIR, whose payload is live and writable.
  It also follows the native descriptor stores and initialization of the
  used length through the first blocking read into that payload. The
  launch theorem takes explicit premises on placement, intact executable
  bytes, and the saved frame at the mapping request.
- `zip-heap-map-any-check` checks the native allocator return and vector
  construction at every admitted free placement, given the saved
  frame at the request. `zip-map-pointer-tail-check` checks the
  seven MIR statements that store both headers and form the payload
  pointer for a symbolic aligned base and live provenance, given the
  preceding sizing locals.
- `zip-map-full-mir-check` executes the full successful MIR continuation
  from the pending map reply to the allocator return at a symbolic
  base. `zip-map-live-gate-check` derives the required occupied image
  byte from the actual launch and pairs an admitted native mapping
  with that source return. The source and the native vector agree on
  the pointer and expose a live 512 KiB payload.
- `zip-heap-map-frame-check` derives the saved frame and intact text
  at the first mapping request from the actual launch trace. Given
  the startup stack headroom and any admitted free mapping, its
  native process theorem reaches the first blocking read with the
  full 512 KiB buffer writable. It proves the buffer disjoint from
  both the caller frame and executable bytes, and follows any modeled
  first reply through the caller's error, EOF, or used-length update
  branch. The input bytes from a successful reply survive those steps.
  An immediate EOF reaches the linked decoder with a zero-length slice.
  A first read of 1 through 262,144 bytes reaches a second blocking
  read at the advanced buffer pointer and with the remaining capacity.
  EOF on that read enters the decoder with the accumulated length.
  The read-prefix lemma proves that successful replies append bytes
  under the stated address-range and frame disjointness premises.
- `zip-main-read-mir-check` follows the optimized source main from
  the nonnull mapping return to the same first read as the native
  process. It checks the source vector store and read request, and the
  update of the accumulated length after a positive reply. The
  source execution uses explicit memory replies at that boundary.
- The growth checks follow a full first read to the linked allocation
  request for 268,959,744 payload bytes. They cover the cache-miss
  call to the zeroed allocator, the modeled mapping, and the return
  of its payload to main after success. The allocation preserves the
  caller descriptor, checks the new mapping headers and zeroed bytes,
  and continues into the linked copy of the initialized 512 KiB prefix.
  A trace from the allocation return follows the copy, caches the old
  pointer in slot 16, and installs the grown vector. It reaches a
  blocking read at the new payload pointer plus 524,288 bytes and
  preserves the copied bytes at the syscall. This trace assumes empty
  cache controls, initialized headers, and disjoint buffers and frames.
  The composed trace begins at the full-vector loop. It preserves
  the caller across the cache miss and follows an admitted kernel
  mapping through the copy, cache store, and second read. EOF at that
  read enters the decoder with the replacement pointer and a 512 KiB
  length. The launch composition preserves the allocation context
  through the full first reply and checks every received byte at
  decoder entry. It uses the stated launch and allocator premises,
  a full first reply, an admitted growth mapping, and a second EOF.
  At the second read the symbolic source effects agree with the
  native buffer address, count, and copied bytes for admitted
  disjoint placements. Full source control flow also replays at
  reference addresses and at one observed pair of addresses. At
  the observed grown address, it continues through EOF and agrees
  with the native decoder entry on the input pointer, length and bytes.
  [Grace mapping sample](fixture/input-growth-relocation-grace.log)
- With that 512 KiB compressed input, the decoder requests a
  2,162,688-byte output buffer. The native proof checks its 16-slot
  cache scan, the modeled `mmap` of `0x281000` bytes, and the return to
  the decoder with a zeroed payload, initialized metadata and the
  original stack pointer. The launch trace continues through this
  allocation under the stated cache and mapping premises.
  Occupied caller bytes survive when they exclude the allocator's
  960-byte stack interval, the sixteen medium-cache slots and the two
  cache controls. The admitted mapping also excludes those bytes.
  At the observed output mapping, the captured source allocator returns
  with matching headers and zeroed output and preserves the input block.
  The composed launch proof carries the saved decoder arguments and
  exact received bytes through allocation. It follows the first
  stored-block header to `__rt_copy`, proves the first 65,531 output
  bytes and return to `0x4196ac`. It then copies 32,773 more bytes from
  `input + 65543` to `output + 65531`, preserving the first block and
  matching the combined output to 98,304 bytes from the received stream.
  The proof derives input writability from the growth and read path and
  requires the two fixture header windows and an input placement outside
  the decoder and allocator frames and the runtime's static area.
  The captured optimized MIR reaches the first bulk load and store at
  the observed input and output placements. It verifies the same copy
  addresses and length, every copied byte, and preservation of the input
  allocation. The proof specializes the input length and first ten bytes
  and allows the remaining input bytes to vary.
- `zip-write-call-check` checks the linked stdout request, the bytes
  offered to Linux, and the return from a modeled reply with SIGPIPE
  ignored. It records the bytes written on success and preserves the
  saved stack frame. The decoder-to-output handoff and write loop
  remain open.
- `zip-heap-map-refusal-scan-check` follows the first 1 MiB `ENOMEM`
  through an empty 85-slot cache sweep, cleanup, the second mapping
  request, and its modeled refusal. It uses explicit stack, cache,
  and TLS premises. The second wrapper's cleanup remains to be
  connected to the out-of-memory trap proof.
- `zip-deterministic-prefix-check` follows the executable Linux runner
  from launch through the first allocator iteration with its fixed
  `sysinfo` bytes, an admitted first probe, and stack headroom. Its
  generator reuses the relational startup proofs.
- `zip-read-call-check` follows the linked stdin call through the actual
  blocking request and the stub return. It preserves the saved frame for
  all read replies with a disjoint output buffer and takes explicit stack
  permission, text, and argument slot premises.
- `zip-read-args-check` derives those argument slots from the linked
  vector descriptor and used length. It checks the optimized MIR
  count, pointer rebase, and syscall expressions. Its process lemmas
  cover blocking at the exact read site, handling the signed return
  value, and following the error, EOF, or positive-count continuation.
  The positive case checks the used-length store and loop backedge.
  Its reusable reply theorem identifies the bytes supplied by the
  kernel and preserves them through the continuation when the input
  buffer is disjoint from the caller's writes.
  The EOF process theorem resumes the blocked read, checks the caller's
  descriptor through the continuation, constructs the input slice, and
  follows the actual decoder call. The caller-frame proof derives the
  descriptor at that boundary from the original vector and the read
  and reply write footprints.
  The loop-header proof checks the capacity guard and reaches the read
  when at least 256 KiB remain. A composed proof covers arbitrary positive
  short reads totaling up to 256 KiB followed by EOF. It preserves every
  received byte and passes the accumulated slice to the decoder under
  the stated caller-frame and buffer premises. The decoder entry proof checks the
  stack guard and the saved link and argument slots. It then matches
  the first native allocation size to the captured MIR and checks the
  actual guard and the call with alignment one. The linked
  out-of-memory routine reaches `BRK`, which the modeled process
  reports as SIGTRAP.
- `zip-svc-check` checks all 49,152 aligned words in the executable mapping
  and proves that a finite modeled process trace stays single threaded if
  each executed `RET` targets a continuation of a certified direct call.
  The checked PC cover accounts for both ordinary and blocking syscall
  replies and the 64 KiB stack probe.
- `zip-svc-check/src/History.antt` checks that the thread table size and
  next TID never decrease. A trace between two single-thread endpoints
  stays single-threaded at every intermediate state, including the
  composed input-growth trace through decoder entry.
- `zip-return-slot-syscalls-check` checks the saved link word across
  process steps, given the actual store, syscall buffer, or mapping
  exclusions. Its linked instruction inventory classifies 95 return
  sites. Establishing those exclusions for the complete program is open.
- `zip-exit-check` follows the exact continuation at `0x410034` through
  masking `x0` and `exit_group` at `0x41003c`, given a returned byte
  and intact text.

The fixed-Huffman initialization proof covers the branch for absent tables
through both native stack guards and the zero fills for the five scratch
arrays used by `Code::new`. It reuses the linked overlapping repeat
theorems and assumes mapped writable stack space below both new frames.
The replay re-quotes the optimized `Table::new` MIR and checks each native
scratch byte against the denoted value of the corresponding MIR array.
It also checks the five packed arrays and zero symbols field in the stack
`Code` object and the native root table and subtables from their seeds to every
entry. The replay checks the three copies assembling the outer stack
object, the full result copy and the native epilogue. The composed
native theorem accounts for the saved words from function entry under
the caller's stack and result-slot premises. The replay executes the
complete captured MIR and checks the recorded compiler layouts.
The assembly reproduction hash and commands are in
[`decoder/fixture/table-layout.txt`](decoder/fixture/table-layout.txt) and
[`decoder/fixture/reproduce-table-layout.sh`](decoder/fixture/reproduce-table-layout.sh).
The encoding theorem relates every defined byte of the returned
`Table` to the captured MIR result. Both fixed-Huffman calls are
checked in one single-threaded process path without syscalls. The second
call preserves the first result, and two linked copies stage the pair on
the stack. The allocation dispatch reads the actual TLS cache pointer
and preserves the staged pair. On the empty-cache path the linked check
continues through the call that initializes the allocator's local arena.
The rest of allocation, table population and decoding remain open.

The proofs use the existing sequential AArch64 model, its Linux launch and
syscall relations, and the standard AnTT native extensions. The Python packer
represents the file bytes as integers, and ELF parsing is in AnTT. The final
process proof still needs runner correspondence beyond the first admitted
stack probe and allocator iteration, the full link from the
program's MIR and runtime calls to the native steps, and the syscall
reachability invariant for every execution.

The [decoder replay](decoder/) checks the leaf and repeat routines,
their captured optimized MIR, and the linked memory helpers.

The [native logs](fixture/) record runs of the same ELF on a Grace CPU with
65,536-byte pages. The [stored-stream test](fixture/stored-growth-grace.py)
checks the input hash and both header windows, verifies the combined
98,304-byte prefix, and compares the full 524,237-byte output with the
original input to the compressor. [Grace transcript](fixture/stored-growth-grace.log)

The independent fixture uses Python's zlib to generate
valid streams around 32 KiB and 64 KiB, along with corrupt and truncated
inputs. To rerun those and the stdin and stdout error cases on Grace, use
`python3 fixture/stdin-grace.py /path/to/decompress`.

The native startup trace also checks the stored auxiliary-vector address,
the thread pointer at `0x47eff0`, its zeroed TLS region, and the probe and
stack mapping derived from the native `prlimit64` and `sysinfo` replies.
It checks the restored SP, updated TLS words, and successful SIGPIPE
installation after stack growth, as well as the linked stdin arguments
and saved return word. The [allocation trace](fixture/first-mmap-grace.log)
checks the 1 MiB mapping request, the aligned Linux reply and both
header words ahead of the buffer used for the first read.
The trace with a 524,288-byte compressed input
also checks the read after the vector grows.
Given a valid compressed file, run
`python3 fixture/trace-arguments.py /path/to/decompress /path/to/zlib-stream /tmp/decoded empty`.
Pass `populated` in place of `empty` for the populated argument and
environment case.

To reproduce the full-capacity input trace on Grace, generate an independent
stored zlib stream that is exactly 524,288 bytes.

```sh
python3 - <<'PY'
import zlib
from pathlib import Path

pattern = bytes(range(251)) * 2090
for size in range(524288 - 160, 524288):
    raw = pattern[:size]
    compressed = zlib.compress(raw, 0)
    if len(compressed) == 524288:
        Path("input.zlib").write_bytes(compressed)
        Path("expected").write_bytes(raw)
        break
else:
    raise RuntimeError("No exact-size stream for this zlib build")
PY
python3 fixture/trace-arguments.py /path/to/decompress input.zlib decoded empty
cmp decoded expected
```

Pass `--vm` after `empty` to record mapping and unmapping arguments.
The [Grace growth log](fixture/input-growth-grace.log) shows the raw
`0x10101000` mapping request, the new 64 KiB-aligned mapping, and the
read into the grown buffer. The model rounds the raw request to
`0x10110000` on a 64 KiB host.
