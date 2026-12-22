#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Restore the exact optimizer delta from the stock source-transport closure."""
from pathlib import Path
import hashlib,shutil,sys

def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()

def inventory(dirname):
    out={}
    for p in sorted(Path(dirname).glob('*.oantt')):
        with p.open('rb') as f:
            assert f.readline()==b'--@ antt-checked 98\n'
            name=f.readline().decode().strip().split(' ',2)[-1]
            n=int(f.readline().decode().strip().split(' ',2)[-1])
        assert name not in out
        out[name]=(p,n)
    return out

orig=inventory('original')
assert len(orig)==4401 and sum(n for p,n in orig.values())==104143
assert digest(orig['Program'][0])=='8ce4965407d42f504ebb4b685799b43f3573d8dd154b4d113c28c691c4d6c0a2'
if sys.argv[1:]==['--pack']:
    new=inventory('joined')
    assert len(new)==4583 and set(orig)<=set(new)
    Path('delta').mkdir()
    with Path('module-order.tsv').open('w') as out:
        for name,(p,n) in new.items():
            print(p.name,name,sep='\t',file=out)
            if name not in orig or digest(p)!=digest(orig[name][0]):
                shutil.copyfile(p,'delta/'+p.name)
delta=inventory('delta')
shared=delta.keys()&orig.keys()
assert len(delta.keys()-orig.keys())==182 and len(shared)==93 and 'Program' not in shared
assert sum(orig[m][1]==delta[m][1] for m in shared)==68
assert sum(orig[m][1]<delta[m][1] for m in shared)==25
modules={**orig,**delta}
assert len(modules)==4583 and sum(n for p,n in modules.values())==115465
if sys.argv[1:]==['--pack']:sys.exit(0)
assert len(sys.argv)==1
out=Path('joined')
out.mkdir()
for line in Path('module-order.tsv').read_text().splitlines():
    filename,name=line.split('\t')
    assert Path(filename).name==filename and filename.endswith('.oantt')
    src,_=modules.pop(name)
    shutil.copyfile(src,out/filename)
assert not modules
