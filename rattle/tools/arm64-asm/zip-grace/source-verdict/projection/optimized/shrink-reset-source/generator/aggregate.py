import json, sys
from pathlib import Path

p=Path("antt-project.json")
config=json.loads(p.read_text())
config["mounts"]["ZipFreeRecent"]=str(Path(sys.argv[1]).resolve())
p.write_text(json.dumps(config,indent=2)+"\n")
text="""from ZipFreeRecent.Finish use pending as recent_pending, Remaining as RecentRemaining,
    slice_derived_after_recent, through_recent_slice
from ZipShrink.Finish use exact_shrink
from ZipShrink.ResetFinish use exact_reset
from TableInlining use PostRefinement
from OptimizerSlice use Row, changes
from ZipGraceOptimizer.WithOrigins use subset
from ZipGraceOptimizer.SourceTransport use compacted, SourceRefinement
from ZipGraceOptimizer.Batch use retains
from ZipGraceOptimizer.Rows use cases, contains
from RattleTables.Table use IsIn
from RattleMirOptimizer.Optimized use AreDerived
from RattleBehavior.Budget use MappingBudget, RuntimeConfig
from RattleDenotation.Program use Program
from RattleLanguage.Options use any, without
from RattleLanguage.Types use scalar
use RattleLanguage.Syntax as M
from Prim.Native.Nat use ℕ
from native.Bool use eqb
from native.List use length
from std.List use List, [], ◌∷◌
from std.Logic use inl, inr
from std.Path use ◌≡◌, refl, subst, sym

abbrev pub newly_checked : List ℕ
newly_checked = [ 0xff05195265777c72, 0xcbf8c1f96859ff98 ]

abbrev pub pending : List ℕ
pending = without (λ id. any (eqb id) newly_checked) recent_pending

abbrev pub Remaining : Type 0
Remaining = (id : ℕ) → IsIn id pending → Row id

pub remaining_count : length pending ≡ 68
remaining_count = refl

pub extend_recent : Remaining → RecentRemaining
extend_recent rest id listed =
    cases (any (eqb id) newly_checked)
      (λ yes. elim (contains id newly_checked yes) [
        inl a ↦ subst Row (sym a) exact_shrink
      | inr (inl a) ↦ subst Row (sym a) exact_reset
      | inr (inr never) ↦ absurd never
      ])
      (λ no. rest id (retains newly_checked recent_pending id listed no))

pub slice_derived_after_shrink_reset : Remaining → AreDerived compacted (subset changes)
slice_derived_after_shrink_reset rest = slice_derived_after_recent (extend_recent rest)

pub through_shrink_reset_slice :
    (mapping : MappingBudget) (config : RuntimeConfig) (source : Program)
    → Remaining
    → SourceRefinement mapping config source (scalar (M.int M.u8))
    → PostRefinement mapping config source
through_shrink_reset_slice mapping config source rest =
    through_recent_slice mapping config source (extend_recent rest)
"""
Path("src/Aggregate.antt").write_text(text)
