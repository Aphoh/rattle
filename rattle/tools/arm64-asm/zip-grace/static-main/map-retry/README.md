# Reached second map request after first ENOMEM

The proof derives the cleanup frame and the actual second mmap request
after the first map refusal. It proves the saved length 524288 and zero
extra argument from the writes of the first map setup, and carries those
words across the first refusal and entry to the cache sweep. It derives
the empty queue, heap gate, TLS word and sentinel from the reached state
and the frozen image. The same 240-byte headroom plus the first request's
frame rights establish the writable cleanup frame. The existing checked
sweep and cleanup proof then reaches the second mmap SVC with the exact
request length and continuation.

The launch theorem retains the previous valid-launch, page geometry,
stack placement, sysinfo reply width and map headroom premises. It
requires that the launch probe's stack limit plus 240 bytes fit below
the first actual map stack pointer. The carried limit provides the
needed sweep guard. The first reply on this path is ENOMEM. The
second reply and its machine-to-MIR continuation remain open.

Run on Linux cluster CPUs with the pinned tools on PATH. The first argument
is the work directory from the full-sweep proof. It contains source/,
refusal-entry/, transport/ and proof/.

    bash replay.sh /path/to/full-sweep-work /path/to/decompress

Both stock kernels accepted 16,450 items and all six named roots without
axioms. Replay checks every exported object hash and all statement hashes.
