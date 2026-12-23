import json,sys
from pathlib import Path
tls=Path(sys.argv[1]).resolve()
p=Path("antt-project.json")
config=json.loads(p.read_text())
config["mounts"]["ZipTlsDestructor"]=str(tls)
p.write_text(json.dumps(config,indent=2)+"\n")
p=Path('src/Finish.antt')
prefix='''from ZipTlsDestructor use pending as tls_pending, Remaining as TlsRemaining,
    slice_derived_after_destructor, through_destructor_slice
from TableInlining use PostRefinement
from OptimizerSlice use changes
from ZipGraceOptimizer.WithOrigins use subset
from ZipGraceOptimizer.SourceTransport use SourceRefinement
from ZipGraceOptimizer.Batch use retains
from ZipGraceOptimizer.Rows use cases, contains
from RattleTables.Table use IsIn
from RattleMirOptimizer.Optimized use AreDerived
from RattleBehavior.Budget use MappingBudget, RuntimeConfig
from RattleLanguage.Options use any, without
from RattleLanguage.Types use scalar
from native.Bool use eqb
from native.List use length
from std.Logic use inl, inr
from std.Path use subst, sym
'''
suffix='''
abbrev pub pending : List ℕ
pending = without (λ id. any (eqb id) [ 0x030190cd36dfe381 ]) tls_pending

abbrev pub Remaining : Type 0
Remaining = (id : ℕ) → IsIn id pending → Row id

pub remaining_count : length pending ≡ 70
remaining_count = refl

pub extend_tls : Remaining → TlsRemaining
extend_tls rest id listed =
    cases (any (eqb id) [ 0x030190cd36dfe381 ])
      (λ yes. elim (contains id [ 0x030190cd36dfe381 ] yes) [
        inl a ↦ subst Row (sym a) exact_free_recent
      | inr never ↦ absurd never
      ])
      (λ no. rest id (retains [ 0x030190cd36dfe381 ] tls_pending id listed no))

pub slice_derived_after_recent : Remaining → AreDerived compacted (subset changes)
slice_derived_after_recent rest = slice_derived_after_destructor (extend_tls rest)

pub through_recent_slice :
    (mapping : MappingBudget) (config : RuntimeConfig) (source : Program)
    → Remaining
    → SourceRefinement mapping config source (scalar (M.int M.u8))
    → PostRefinement mapping config source
through_recent_slice mapping config source rest =
    through_destructor_slice mapping config source (extend_tls rest)
'''
s=p.read_text()
assert 'pub extend_tls' not in s
p.write_text(prefix+s+suffix)
