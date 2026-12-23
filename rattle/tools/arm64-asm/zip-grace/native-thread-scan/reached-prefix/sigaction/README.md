# Localize reached rt_sigaction calls

The proof checks the actual setup word at all 27 SVC locations in the
frozen executable pages. Only 0x4104ec has a preceding setup for syscall
134. Under the native prefix proof's reached saved-return-word premise,
the only reached syscall with number 134 is at that address. The same
checked invariant bounds x8 to its zero-extended 16-bit immediate.

Successful startup is separately checked to install SIGPIPE ignore.
Later execution still needs the reached argument and memory conditions
at any subsequent visit to this site, together with preservation of
other signal dispositions.

Run on a cluster CPU with the pinned stock AnTT tools and exporter.
Both stock kernels accepted 14,611 items and all three named roots
without axioms.

    bash replay.sh /path/to/prepared/source
