#!/usr/bin/env python3
from pathlib import Path
from collections import Counter
import csv,hashlib,re,sys,json
base=Path(sys.argv[1]).resolve()/'rattle/tools/arm64-asm/proofs'
pre=base/'zip-optimizer-check'
post=base/'zip-complete-mir-check'/'src'
old=Path(__file__).resolve().parents[1]/'input'
core=old
def table(p):
    return list(csv.DictReader(p.open(),delimiter='\t'))
statics=table(core/'statics.tsv')
assert hashlib.sha256((core/'statics.tsv').read_bytes()).hexdigest()=='32e11a4990b85b7be81cf1355626d0943208925e96bd7df7895b3772df832180'
vis=[int(row['id_hex'],16) for row in statics if row['main_scan']=='1']
hidden={int(row['id_hex'],16) for row in statics if row['main_scan']=='0'}
native={int(row['item_id'],16):row['symbol'] for row in table(old/'functions.tsv')}
ledger={int(row['function_id_hex'],16):row for row in table(old/'optimizer/ledger.tsv')}
items={}
for path in sorted(post.glob("Mir*.antt")):
    for n,ty,term in re.findall(r"abbrev pub item(\d+) : M\.(\w+)\nitem\d+ = (.*)",path.read_text()):
        assert int(n) not in items
        items[int(n)]=(ty,path.stem+'.item'+n,term)
s=(post/'Crates.antt').read_text()
byid={int(k):int(v) for k,v in re.findall(r'record \{0 = (\d+); 1 = Mir\d+.item(\d+)',s)}
for n,(ty,label,term) in items.items():
    if ty=='Static':
        k=int(re.search('id = (\\d+);',term)[1])
        assert k not in byid
        byid[k]=n
assert len(items)==len(byid)==2799
assert set(ledger)=={i for i,n in byid.items() if items[n][0]=='Function'}
def kind(i):return items[byid[i]][0]
def status(i):return ledger[i]['status'] if kind(i)=='Function' else kind(i)
def refs(i):
    return {n for n in map(int,re.findall(r'\b\d+\b',items[byid[i]][2])) if n in byid}
def candidate(roots):
    pending=list(roots)
    seen=set()
    while pending:
        i=pending.pop()
        if i in seen:continue
        seen.add(i)
        pending.extend(refs(i))
    return seen
main=0x99f2443abf5b7e5b
source=candidate([main,*vis])
linked=candidate([*native,*vis])
for label,tests in [('main+visible',source),('native+visible',linked),('bare-native',native),('not-in-main',native.keys()-source)]:
    print(label,len(tests),dict(Counter(kind(i) for i in tests)),dict(Counter(status(i) for i in tests if i in ledger)),flush=True)
print('native missing',[(x,native[x]) for x in native.keys()-source])
print('hidden hit',hidden&linked,'other statics hit',[hex(i) for i in linked if kind(i)=='Static' and i not in vis])
assert not hidden&linked
assert len(native)==83 and set(native.values())=={f'rt_f{n}' for n in range(83)}
assert len(vis)==31 and len(hidden)==23 and len(statics)==54
assert native.keys()<=linked
assert not any(kind(i)=='Static' and i not in vis for i in linked)
assert set(native)-source=={0x5109202a825b3ef6}
names=[i for i in byid if i in linked and kind(i)!='Static']
changed=[i for i in names if i in ledger and status(i)!='retained']
print('selected names',len(names),'changed',len(changed),'pending',sum(status(i).startswith('pending') for i in changed))
with open('slice.tsv','w') as out:
    print('id_hex','kind','status','optimized_term','native_symbol','captured_name',sep='\t',file=out)
    for i in names:
        print(f'{i:016x}',kind(i),status(i),items[byid[i]][1],native.get(i,'-'),ledger.get(i,{}).get('captured_name','-'),sep='\t',file=out)
def lines(xs):
    return '[\n'+'\n'.join('    '+', '.join(f'0x{i:016x}' for i in xs[n:n+5])+(',' if n+5<len(xs) else '') for n in range(0,len(xs),5))+'\n  ]'
s=Path("slice.tsv").read_text().splitlines()
pending=[x for x in s[1:] if x.split("\t")[2].startswith('pending')]
assert len(names)==144 and len(changed)==80 and len(pending)==78
Path('missing.tsv').write_text("\n".join([s[0],*pending])+"\n")
Path('src').mkdir(exist_ok=True)
m=json.loads((pre/'antt-project.json').read_text())
m['mounts']={k:str((pre/v).resolve()) for k,v in m['mounts'].items()}
m['mounts'][m['name']]=str(pre)
m['name']='OptimizerSlice'
Path('antt-project.json').write_text(json.dumps(m,indent=2)+'\n')
Path('src/Lib.antt').write_text("""from Prim.Native.Nat use ℕ
from RattleDenotation.Program use Program
from RattleMirOptimizer.Inlined use with_functions
from RattlePruning.Proofs.Checking use is_closed
from ZipGraceOptimizer.SourceTransport use compacted
from ZipGraceOptimizer.Result use optimized
from ZipGraceOptimizer.WithOrigins use subset
from std.List use List, [], ◌∷◌
from std.Path use refl, ◌≡◌
from std.Bool use true

abbrev pub names : List ℕ
names = """+lines(names)+"""

abbrev pub changes : List ℕ
changes = """+lines(changed)+"""

abbrev pub post : Program
post = with_functions compacted optimized.functions

abbrev pub partial : Program
partial = with_functions compacted (subset changes)

pub closed : is_closed post 0x99f2443abf5b7e5b names ≡ true
closed = refl
""")

