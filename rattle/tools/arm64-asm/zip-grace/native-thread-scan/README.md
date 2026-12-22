# Inspect every aligned word in the frozen executable pages

The AnTT scan checks 49,152 aligned words in the three executable 64 KiB
pages with the existing AArch64 decoder. Its loader lemma obtains those
bytes from a valid frozen launch. A second lemma connects fetch to the
checked instructions whenever the text bytes are preserved and PC is
aligned and in range.

For each decoded SVC, the scan checks zero immediate and a preceding
MOVZ to x8. Only the instruction at 0x410720 can have a preparation for
clone. None prepare clone3. The direct-target proof checks that no direct
branch enters the spawn stub from outside it or lands directly at an SVC
inside the executable pages. The preceding instruction outside the stub
is a UDF. The separate diagnostic in scan.py is outside the proof.

The reachability argument still needs text preservation through the
complete run, control of indirect targets and kernel resume locations,
and a proof that a reached SVC executes after its recorded preparation.

## Replay

Use the prepared source tree from the parent Grace replay. Run on a
cluster CPU and put the stock AnTT binaries and pinned export-closure on
PATH.

    bash replay.sh /path/to/prepared/source /path/to/decompress

The script compares the complete re-quoted ELF with the source tree,
rebuilds the proof closure with a clean cache, and verifies the object
manifest. Both stock kernels checked 10,526 items and 11 named roots
with no axioms. The tool and ELF hashes are checked by replay.sh. The
manifest digest is 805bc91e4f288709d1ec7fd1c333bda157db393d44c83dd11b2a3422d2198fb3.
