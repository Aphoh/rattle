#!/usr/bin/env python3
from scan import p,q,rows,parts,flatten_bodies
from collections import Counter

def tree(t):
    yield t
    for arg in t[1:]:yield from tree(arg)

def branch_peels(t,previous):
    tests=[]
    for form in tree(t):
        if form[0]!='loop':continue
        items=flatten_bodies(form[1])
        for prev,cur in zip(items,items[1:]):
            if prev[0]!='assign' or prev[2][0]!='binary':continue
            if cur[0]!='cond' or cur[1]!=['copy',prev[1]]:continue
            if cur[3]!=['seq',['exit',['1']],['skip']]:continue
            if previous and cur[2]==['skip']:continue
            if not previous and cur[2]!=['skip']:continue
            tests.append(prev[2][1][0])
    return Counter(tests)

checked={0x24ef6f9b11240ea6,0xbe2b65b7b0893bc1,0x5109202a825b3ef6,0x030190cd36dfe381,0xff05195265777c72,0xcbf8c1f96859ff98,0xa0335f2393448e51}
missing=[row for row in rows if int(row['id_hex'],16) not in checked]
assert len(missing)==67
print('id\tsymbol\tcomparison_kind\tname')
for row in missing:
    k=int(row['id_hex'],16)
    if k not in p or k not in q:continue
    a,b=parts(p[k][2]),parts(q[k][2])
    if not a or not b:continue
    paired=branch_peels(a[-1],True)&branch_peels(b[-1],False)
    if paired:print(row['id_hex'],row['native_symbol'],','.join(paired.keys()),row['captured_name'],sep='\t')
