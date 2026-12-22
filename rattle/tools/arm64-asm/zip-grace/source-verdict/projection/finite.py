#!/usr/bin/env python3
"""Emit proof declarations over the two real dictionaries. No dependence on scanned body equalities."""
from pathlib import Path
import sys,hashlib
assert hashlib.sha256(Path("names.txt").read_bytes()).hexdigest()=="72c31491d8b01a7e6dc5be829299a4b7897a177f785871414f38cd7d0d8fbc52"
assert hashlib.sha256(Path("bound2.core.antt").read_bytes()).hexdigest()=="dd5b0547a1db4bd5807134ad410147f6eb0bf1aa3aa88e2b9a047f415757f594"
ids=[int(x,16) for x in Path("names.txt").read_text().splitlines()]
assert len(ids)==657 and len(set(ids))==657
if len(sys.argv)>1:
    ids=[ids[int(i)] for i in sys.argv[1:]]
print(Path("bound2.core.antt").read_text())
print(r'''
"GraceZipVerdict.tame" : "RattleMirOptimizer.Foreign.IsTame" "GraceZipVerdict.actual_program".foreign
"GraceZipVerdict.tame" = record {
  script = λ _ _ _. "RattleMirOptimizer.Foreign.faults";
  follows = λ id args result. ⟨i⟩ "GraceZipVerdict.actual_program".foreign id args result}

"GraceZipVerdict.kept" : "RattlePruning.Pruned.Items"
"GraceZipVerdict.kept" = "RattlePruning.Pruned.items_of" "ZipGraceOptimizer.ProjectedSelection.projection"

"GraceZipVerdict.matches" : "Prim.Native.Nat.ℕ" → Type 0
"GraceZipVerdict.matches" = "RattlePruning.Pruned.IsSameAt" "GraceZipVerdict.kept"
    ("RattlePruning.Pruned.items_of" "GraceZipVerdict.actual_program")

"GraceZipVerdict.agreement" : "std.List.Defs.List" {0} "Prim.Native.Nat.ℕ" → Type 0
"GraceZipVerdict.agreement" = λ items. (id : "Prim.Native.Nat.ℕ") →
  "RattleTables.Table.IsIn" "Prim.Native.Nat.ℕ" id items → "GraceZipVerdict.matches" id

"GraceZipVerdict.extend" : (x : "Prim.Native.Nat.ℕ") →
  (xs : "std.List.Defs.List" {0} "Prim.Native.Nat.ℕ") →
  "GraceZipVerdict.matches" x → "GraceZipVerdict.agreement" xs →
  "GraceZipVerdict.agreement" ("RattleGenerated.Terms.cons" {0} "Prim.Native.Nat.ℕ" x xs)
"GraceZipVerdict.extend" = λ x xs own rest id.
  "std.Logic.⊎_elim" {0, 0, 0} ("std.Path.◌≡◌" {0} "Prim.Native.Nat.ℕ" id x)
    ("RattleTables.Table.IsIn" "Prim.Native.Nat.ℕ" id xs) ("GraceZipVerdict.matches" id)
    (λ eq. "std.Path.subst⁻¹" {0, 0} "Prim.Native.Nat.ℕ" "GraceZipVerdict.matches" id x eq own)
    (rest id)

"GraceZipVerdict.empty" : "std.List.Defs.List" {0} "Prim.Native.Nat.ℕ"
"GraceZipVerdict.empty" = "RattleGenerated.Terms.nil" {0} "Prim.Native.Nat.ℕ"

"GraceZipVerdict.empty_matches" : "GraceZipVerdict.agreement" "GraceZipVerdict.empty"
"GraceZipVerdict.empty_matches" = λ id. "Prim.absurd" {0} ("GraceZipVerdict.matches" id)
''')
for x in ids:
    label=f'"GraceZipVerdict.item_{x:016x}"'
    arg=f'(\\nat {x})'
    print(f'{label} : "GraceZipVerdict.matches" {arg}')
    print(f'{label} = record {{')
    for field,table in [('function','functions'),('type','types'),('impl','impls'),('thread_local','thread_locals')]:
        sep=';' if field!='thread_local' else '}'
        print(f'  {field} = ⟨i⟩ "GraceZipVerdict.kept".{table} {arg}{sep}')
    print()
tail='"GraceZipVerdict.empty"'
matching='"GraceZipVerdict.empty_matches"'
for i,x in reversed(list(enumerate(ids))):
    now=f'"GraceZipVerdict.ids_{i}"'
    own=f'"GraceZipVerdict.matching_{i}"'
    arg=f'(\\nat {x})'
    print(f'{now} : "std.List.Defs.List" {{0}} "Prim.Native.Nat.ℕ"')
    print(f'{now} = "RattleGenerated.Terms.cons" {{0}} "Prim.Native.Nat.ℕ" {arg} {tail}')
    print(f'{own} : "GraceZipVerdict.agreement" {now}')
    print(f'{own} = "GraceZipVerdict.extend" {arg} {tail} "GraceZipVerdict.item_{x:016x}" {matching}\n')
    tail,matching=now,own
if len(sys.argv)==1:
    print(r'''
"GraceZipVerdict.all_items_agree" : "GraceZipVerdict.agreement" "ZipGraceOptimizer.ProjectedSelection.reachable_names"
"GraceZipVerdict.all_items_agree" = "GraceZipVerdict.matching_0"

"GraceZipVerdict.actual_prunes" : "RattlePruning.Pruned.IsPruned" "GraceZipVerdict.actual_program" (\nat 11093003851276189275) "GraceZipVerdict.kept"
"GraceZipVerdict.actual_prunes" = "ZipGraceOptimizer.ProjectedSelection.source_prunes_to_projection" "GraceZipVerdict.actual_program"
  "GraceZipVerdict.statics_agree" "GraceZipVerdict.tame" "GraceZipVerdict.all_items_agree"
''')

