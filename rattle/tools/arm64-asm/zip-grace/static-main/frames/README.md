# Preserve suspended caller words

The shared function-frame proof already keeps private, unlent caller
bytes above the callee's entry top. The ARM64 adapter reads the same word
from the matched native RAM on each side of that proof. A valid saved
return word remains valid when the range is still mapped and all eight
bytes are protected by the shared frame law.

The first native map refusal also preserves suspended caller words at
or above the entered stack pointer. The proof uses the existing checked
write range of that routine. Its writes are below the current stack
pointer or in the two fixed runtime slots. The admitted return path
keeps a valid suspended caller frame without repeating the assembly proof.

This result applies to suspended callers. To establish every reached
restore, the native trace must link each current frame's save to its
actual restore and check the stores within that frame's own activation.

The stock kernels checked 11,673 items and all five named roots with no
axioms. Replay on a cluster CPU with the pinned tools on PATH. Use the
prepared source tree from the first-refusal replay.

    bash replay.sh /path/to/prepared/source /path/to/decompress
