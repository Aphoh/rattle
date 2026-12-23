# Frozen Grace main-limit restore

This proof targets the frozen ARM64 `decompress` ELF with SHA-256
`3fd7c2daf0bfa247db0a6507f3d36dc71f3064c8dc75b565eb44dedf96d2a866`.
It builds on the merged handler/write/report source. It also reuses the
startup code proof and the same shared return-landing predicate as the
single-actor proof.

The existing `ProbeRestore` proof is split at the actual
`LDP x29, x30, [sp], #128` at `0x410640`. At that point both the checked
`-EINVAL` and successful grown-probe continuations preserve the saved
return across the TLS writes in `__rt_set_stack`. The exact word
`0x41002c` is the checked return from the startup BL at `0x410028` and
satisfies the shared `Landing` used by `OtherRestores`.

`discharges_main_limit` replaces the required landing at that selected site
with a premise matching each reached occurrence to a checked continuation.
`OtherThanMainLimit` retains the landing premise for the other covered
sites. The earlier write/report discharges still apply.

The all-visits match remains open. A BL at `0x41063c` makes `0x410640` a
valid `CallReturn`. The existing guard on a RET to that address alone
therefore provides no identity for the invocation of `__rt_set_stack`
and no provenance for the saved word of the earlier main-limit frame. The
checked `main_limit_restore_is_call_return` root supplies that admissible
return target. The next closing premise is a reached return-origin or
startup-phase invariant matching the selected frame to one of the two
proved probe replies.

## Replay

```sh
./replay-source.sh /path/to/prepared/reduced-handler-project /path/to/new-output
tar -xzf frozen-startup-restore-objects.tgz
./replay-objects.sh objects
```

The source script copies the prepared project and the startup-tail proof into
a private directory. It verifies the relevant basis hashes, applies the
split as a focused patch, and checks both libraries. The object replay verifies
each object hash then runs the seven named roots in both stock kernels.

Stock replay passed both kernels with 16,264 items from 569 modules and
no axioms for any of the seven roots. Native nat, char and string evaluation
participated in 5,293 items.
