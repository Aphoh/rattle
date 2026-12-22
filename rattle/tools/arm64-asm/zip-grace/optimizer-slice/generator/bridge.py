from pathlib import Path
import re
import sys
p=Path(sys.argv[1]).resolve()/'rattle/tools/arm64-asm/proofs/zip-optimizer-check/src'
issued=(p/'Issued.antt').read_text()
imports = '''-- SPDX-License-Identifier: Apache-2.0
-- Restricted optimizer witness with pre- and post-optimization statics kept identical.
from RattleBehavior.Behavior use IsSafe, AllowsAt, HangingCalls, Behavior
from RattleBehavior.Budget use MappingBudget, RuntimeConfig
from RattleLanguage.Options use any, without
from RattleLanguage.Syntax use Function, Ty, u8
from RattleLanguage.Types use scalar
from RattleLanguage.Value use Callee
from RattleMirOptimizer.Copying use Instances, copy_next, copy_nothing, copy_assign, copy_return
from RattleMirOptimizer.Matching use no_pairs, next_pair, same_binary, same_truncating_cast, same_construct
from RattleMirOptimizer.Renaming use same_constant, same_copy
from RattleMirOptimizer.Optimized use AreDerived, Derived, from_source
from RattleMirOptimizer.Inlined use origin, plain_callee
from RattleMirOptimizer.Proofs.Optimized use optimizing_composes_at
from RattleMirOptimizer.Proofs.BlockIds.Linux use linux_ignores_ids
from RattlePruning.Proofs.Theorem use pruning_composes_at
from ZipGraceOptimizer.SourceTransport use at_entry
from ZipGraceOptimizer.Result use entry
from ZipGraceOptimizer.Origins use captured
from ZipGraceOptimizer.Rows use cases, contains
from ZipGraceOptimizer.Batch use present, retains
from ZipGraceOptimizer.CopyRows use certify_again
from native.Bool use eqb
from native.List use length
from std.Bool use cond, false
from std.Option use Option, some, none, none-ne-some
'''
imports += '\n'.join(re.findall(r'^from ZipGrace\S+ use item\d+ as (?:old|new)_(?:59|72)$', issued, re.M))+'\n'
prefix = Path('src/Lib.antt').read_text()
s=imports+prefix+'''

abbrev pub picked : Instances
picked id = cond (any (eqb id) changes)
    (elim (compacted.functions id) [ some _ ↦ none | none ↦ captured id ]) none

abbrev pub Row : ℕ → Type 0
Row id = (f : Function) × (optimized.functions id ≡ some f)
         × Derived compacted picked (origin (picked id) id) f

abbrev pub checked : List ℕ
checked = [ 0x1be503e384339d6d, 0x99ffd36f51388c48 ]

abbrev pub open_rows : List ℕ
open_rows = without (λ j. any (eqb j) checked) changes

abbrev pub StillNeeded : Type 0
StillNeeded = (id : ℕ) → IsIn id open_rows → Row id

pub counts : (length names ≡ 144) × (length changes ≡ 80) × (length open_rows ≡ 78)
counts = (refl, refl, refl)

'''
for i,d in [(59,'0x1be503e384339d6d'),(72,'0x99ffd36f51388c48')]:
    tmpl=issued.split('certify_copy old_%d new_%d instances'%(i,i))[1].split('\n\n')[0].strip().splitlines()
    s+='''pub row_%d : Row %s
row_%d =
    (new_%d, refl, from_source (plain_callee %s) old_%d new_%d refl (
       certify_again old_%d new_%d [] picked
        '''%(i,d,i,i,d,i,i,i,i)
    s+=tmpl[0]+' compacted (λ _. false)\n'+'\n'.join(tmpl[1:])+'))\n\n'
s+='''
supplied : (id : ℕ) → IsIn id checked → Row id
supplied id member = elim member [
    inl a ↦ subst Row (sym a) row_59
  | inr later ↦ elim later [
        inl b ↦ subst Row (sym b) row_72
      | inr never ↦ absurd never
    ]
  ]

new_if_chosen : (before : Option Function) (candidate : Option Callee) (callee : Callee) →
    (elim before [ some _ ↦ none | none ↦ candidate ]) ≡ some callee → before ≡ none
new_if_chosen (some _) _ callee found = absurd (none-ne-some callee found)
new_if_chosen none _ _ _ = refl

pub complete_slice : StillNeeded → AreDerived compacted (subset changes)
complete_slice rest = record {
    instances = picked;
    are_new = λ id callee h. cases (any (eqb id) changes)
        (λ yes. new_if_chosen (compacted.functions id) (captured id) callee (rw (yes) at h))
        (λ absent. absurd (none-ne-some callee (rw (absent) at h)));
    are_unused = λ _ _ _. refl;
    changed = changes;
    shared = [];
    others = λ id. cases (any (eqb id) changes)
        (λ same. inl (contains id changes same))
        (λ diff. inr (rw (diff) refl, inr (rw (diff) refl)));
    derived = λ id listed.
        let check : Row id = cases (any (eqb id) checked)
            (λ yes. supplied id (contains id checked yes))
            (λ no. rest id (retains checked changes id listed no)) in
        (check.0, rw (present id changes listed) check.1, check.2);
    still_shared = λ _ never. absurd never;
    is_tame = no_code_is_tame;
}

pub full_post_if_derived :
    (mapping : MappingBudget) (config : RuntimeConfig)
    → AreDerived compacted (subset changes)
    → IsSafe (at_entry config compacted (scalar (Ty.int u8)))
    → IsSafe (at_entry config post (scalar (Ty.int u8)))
        × ((hanging : HangingCalls) (behavior : Behavior)
            → AllowsAt (at_entry config post (scalar (Ty.int u8))) mapping hanging behavior
            → AllowsAt (at_entry config compacted (scalar (Ty.int u8))) mapping hanging behavior)
full_post_if_derived mapping config derived safe =
    let (mid, back) = optimizing_composes_at mapping config compacted (subset changes) entry derived
       (λ _. refl) linux_ignores_ids safe in
    let (out, before) = pruning_composes_at mapping config partial 0x99f2443abf5b7e5b (items_of post)
       (scalar (Ty.int u8)) main_pruned mid in
    (out, λ hanging behavior allowed. back hanging behavior (before hanging behavior allowed))

pub after_slice :
    (mapping : MappingBudget) (config : RuntimeConfig)
    → StillNeeded
    → IsSafe (at_entry config compacted (scalar (Ty.int u8)))
    → IsSafe (at_entry config post (scalar (Ty.int u8)))
        × ((hanging : HangingCalls) (behavior : Behavior)
            → AllowsAt (at_entry config post (scalar (Ty.int u8))) mapping hanging behavior
            → AllowsAt (at_entry config compacted (scalar (Ty.int u8))) mapping hanging behavior)
after_slice mapping config rest = full_post_if_derived mapping config (complete_slice rest)
'''
Path('src/Lib.antt').write_text(s)

