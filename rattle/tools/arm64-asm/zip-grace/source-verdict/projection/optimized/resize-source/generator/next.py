#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Apply two syntax-directed optimizer rules to every pending linked-slice replacement."""
import csv,sys,re,json
from pathlib import Path
from issuer import parse, elements, pairs, product, listing, body, items

base=Path(sys.argv[1]).resolve()/'rattle/tools/arm64-asm/proofs'
pilot=Path(sys.argv[2]).resolve()
target=Path.cwd()
out=target/'src'
out.mkdir(exist_ok=True)
project=json.loads((pilot/'antt-project.json').read_text())
project['mounts']['OptimizerSlice']=str(pilot)
project['name']='SliceExtensions'
(target/'antt-project.json').write_text(json.dumps(project,indent=2)+'\n')
def source(name):
    src=base/name/'src'
    ix=items(src/'Crates.antt')
    terms={int(n):v.replace('M.','') for m in src.glob('Mir*.antt') for n,v in re.findall(r'^item(\d+) = (.+)$',m.read_text(),re.M)}
    return {k:(f'Mir{m}',int(n),terms[int(n)]) for k,(m,n) in ix.items()}
def split(v):
    m=re.fullmatch(r'record \{generics = (.*?); parameters = (.*?); result = (.*?); variables = (.*?); body = (.*?); \}',v)
    if not m:return None
    return len(list(elements(parse(m[2])))),parse(m[5])
def extract(x):
    stmts=[]
    while x[0]=='seq':
        stmts.append(x[1]);x=x[2]
    if x[0]!='skip': return []
    return stmts
def local_pairs(s,t):
    if s[0]!=t[0] or len(s)!=len(t):raise ValueError()
    if s[0]=='copy' or s[0]=='call':
        yield (int(s[1][0]),int(t[1][0]))
        s=s[2:];t=t[2:]
    else:
        if not s[1:] and s!=t:raise ValueError()
        s=s[1:];t=t[1:]
    for a,b in zip(s,t):
        yield from local_pairs(a,b)
def generate(v,w):
    a=split(v)
    b=split(w)
    if not a or not b or a[0]!=b[0]:return
    n=a[0]
    left,right=extract(a[1]),extract(b[1])
    if (len(right)==1 and right[0][0]=='abort' and len(left)>1 and left[0]==right[0]):
        return 'truncate_after_abort', n, {}, set(),body(b[1])
    if (len(left)>len(right)==2 and right[0][0]=='call' and right[1][0]=='return'
       and all(st[0]=='assign' for st in left[:-2])):
        try:
            renaming=[(i,i) for i in range(n)]
            for s,t in zip(left[-2:],right):renaming+=list(local_pairs(s,t))
            forward=dict(renaming)
            if len(set(renaming))!=len(forward) or len(set(forward.values()))!=len(forward):return
            dead={int(st[1][0]) for st in left[:-2]}
            if dead.intersection(forward):return
            term=body(b[1])
            for _ in left[:-2]:term='(drop_assignment refl refl '+term+')'
            return 'dead_assignments_then_direct_call', n, forward, dead,term
        except ValueError:return

p=source('zip-optimizer-check')
q=source('zip-complete-mir-check')
table=list(csv.DictReader((pilot/'slice.tsv').open(),delimiter='\t'))
certificates=[]
for row in table:
    if not row['status'].startswith('pending'):continue
    key=int(row['id_hex'],16)
    if key not in p:continue
    old_id,a,v=p[key]
    new_id,b,w=q[key]
    found=generate(v,w)
    if not found:continue
    family,n,forward,dead,term=found
    backward={y:x for x,y in forward.items()}
    typed=product(["(refl, refl)" if x in forward else "tt" for x in range(max(forward,default=-1)+1)])
    calls=pairs('refl' for _ in range(n))
    kept=product(['refl']*n)
    old,new=f'old_{b}',f'new_{b}'
    imports=f'from ZipGraceOptimizer.{old_id} use item{a} as {old}\nfrom ZipGraceCompleteMir.{new_id} use item{b} as {new}\n'
    arguments=f'{listing(forward)} {listing(backward)}'
    starts='(record { has_terms = refl; has_layouts = refl })'
    oldpat=old
    if family=='truncate_after_abort':
        oldpat='(record '+old+' { body = '+new+'.body })'
        start=f'''after_copying (λ _. none) (λ _. none)
          (after_pass (environment {old})
            (as_written {key} {old} (environment {old}) refl {starts})
            {starts} (by_rearranging {new}.body (takes_first (at_start _) (ends _ refl))))
          (λ _ f h. absurd (none-ne-some f h))
          (λ _ f h. absurd (none-ne-some f h))'''
        host='(offering compacted (λ _. none) (λ _. none))'
    else:
        start=f'from_source (plain_callee {key}) {old} {new} refl'
        host='compacted'
    proof=f'''pub row_{b} : Row {key}
row_{b} =
    ({new}, refl, {start}
       (certify_again {oldpat} {new} [] picked
          {arguments} {host} (removed {listing(forward)})
          {starts} {starts}
          {kept} {calls} refl {typed}
          {term}))
'''
    certificates.append((row,family,imports,proof,f'row_{b}'))
    print(row['id_hex'],family,f'row_{b}')
if len(certificates)!=4:raise ValueError('unexpected example count')
s='''-- SPDX-License-Identifier: Apache-2.0
-- Generated candidates checked on the unchanged compacted source and exact post functions.
from OptimizerSlice use Row, StillNeeded, picked, open_rows, after_slice, post
from RattleBehavior.Behavior use IsSafe, AllowsAt, HangingCalls, Behavior
from RattleBehavior.Budget use MappingBudget, RuntimeConfig
from RattleLanguage.Syntax use Ty, u8
from RattleLanguage.Types use scalar
from Prim.Native.Nat use ℕ
from RattleLanguage.Options use any, without
from RattleMirOptimizer.Control use takes_first, at_start, ends
from RattleMirOptimizer.Copying use copy_next, copy_nothing, copy_return, copy_call, drop_assignment, copy_abort
from RattleMirOptimizer.Matching use next_pair, no_pairs, same_function
from RattleMirOptimizer.Renaming use same_constant, same_copy
from RattleMirOptimizer.Optimized use from_source, after_copying, after_pass, as_written, by_rearranging, offering
from RattleMirOptimizer.Inlined use plain_callee
from RattleTables.Table use IsIn
from ZipGraceOptimizer.SourceTransport use compacted, at_entry
from ZipGraceOptimizer.Propagation use removed
from ZipGraceOptimizer.CopyRows use certify_again, environment
from ZipGraceOptimizer.Rows use cases, contains
from ZipGraceOptimizer.Batch use retains
from std.Logic use inl, inr
from std.List use List, [], ◌∷◌
from std.Option use some, none, none-ne-some
from std.Path use subst, sym, refl, ◌≡◌
from native.Bool use eqb
from native.List use length
'''
s+=''.join(c[2] for c in certificates)+'\n'+'\n'.join(c[3] for c in certificates)
ids={c[0]['id_hex'] for c in certificates}
s+='\nabbrev pub more : List ℕ\nmore = [ '+', '.join('0x'+c[0]['id_hex'] for c in certificates)+' ]\n\n'
s+='''abbrev pub pending : List ℕ
pending = without (λ j. any (eqb j) more) open_rows

abbrev pub Missing : Type 0
Missing = (id : ℕ) → IsIn id pending → Row id

pub remaining_count : length pending ≡ 74
remaining_count = refl

supply : (id : ℕ) → IsIn id more → Row id
supply id member = '''
t='absurd member'
for c in reversed(certificates):
    t='elim member [ inl a ↦ subst Row (sym a) '+c[4]+' | inr member ↦ '+t+' ]'
s+=t+'''

pub extended : Missing → StillNeeded
extended rest id listed =
    cases (any (eqb id) more)
        (λ yes. supply id (contains id more yes))
        (λ no. rest id (retains more open_rows id listed no))

pub after_extensions :
    (mapping : MappingBudget) (config : RuntimeConfig)
    → Missing
    → IsSafe (at_entry config compacted (scalar (Ty.int u8)))
    → IsSafe (at_entry config post (scalar (Ty.int u8)))
        × ((hanging : HangingCalls) (behavior : Behavior)
            → AllowsAt (at_entry config post (scalar (Ty.int u8))) mapping hanging behavior
            → AllowsAt (at_entry config compacted (scalar (Ty.int u8))) mapping hanging behavior)
after_extensions mapping config rest = after_slice mapping config (extended rest)
'''
(out/'Lib.antt').write_text(s)
with open('issued.tsv','w') as f:
    print('id_hex','family','root',sep='\t',file=f)
    for row,family,_,_,root in certificates:print(row['id_hex'],family,'SliceExtensions.'+root,sep='\t',file=f)
pending=[r for r in table if r['status'].startswith('pending') and r['id_hex'] not in ids]
assert len(pending)==74
with open('missing.tsv','w') as f:
    w=csv.DictWriter(f,pending[0].keys(),delimiter='\t',lineterminator='\n')
    w.writeheader();w.writerows(pending)

