#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import hashlib,re,sys
def read(path):
    text=Path(path).read_text()
    assert text.endswith('passed\n')
    hashes=dict(re.findall(r'^-- content hash of "([^"]+)": ([0-9a-f ]+)$',text,re.M))
    roots=dict(re.findall(r'^-- content hash of the statement of "([^"]+)": ([0-9a-f]+);',text,re.M))
    return hashes,roots
current,goals=read(sys.argv[3])
assert len(goals)==54
for path,n in [(sys.argv[1],21),(sys.argv[2],31)]:
    previous,roots=read(path)
    assert len(roots)==n
    assert all(goals[name]==h for name,h in roots.items())
    changed={name for name,h in previous.items() if current.get(name)!=h}
    if changed:print('changed dependencies',len(changed),sorted(changed)[:10])
    assert not changed
    print('Earlier statements retained',len(roots),'rendered dependency hashes retained',len(previous))
def table(dirname):
    rows={}
    for p in Path(dirname).glob('*.oantt'):
        with p.open('rb') as f:
            assert f.readline()==b'--@ antt-checked 98\n'
            name=f.readline().decode().strip().split(' ',2)[2]
            if name=='Program' or name.startswith('Quoted-'):
                rows[name]=hashlib.sha256(p.read_bytes()).hexdigest()
    return rows
a,b=table('original'),table('joined')
assert a==b and 'Program' in a
print('Identical Program closure module',a['Program'])
print('Identical Quoted-* modules',len(a)-1)
print('Quoted code layers',sum(name.startswith('Quoted-') and name.endswith('.code') for name in current))
