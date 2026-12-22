#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import re,sys,hashlib
s=Path(sys.argv[1]).read_text()
kind=sys.argv[2]
base=Path(__file__).resolve().parent
assert kind in ('full','slice')
assert re.findall('(?m)^kernel: (.*)$',s)==['new','proved']
if kind=='full':
    assert s.count('4583 modules checked; not checked: 0 files with statements alone, 0 second files with the same items; not read: 0 other files')==2
assert s.endswith('passed\n')
roots=re.findall(r'-- content hash of the statement of "([^"]+)": ([0-9a-f]{64}); [^\n]+\n-- it rests on ([0-9]+) other items; [^\n]+; axioms: none',s)
inv=sorted(set(line for line in s.splitlines() if line.startswith('-- content hash of "')))
fingerprint=hashlib.sha256(('\n'.join(inv)+'\n').encode()).hexdigest()
assert len(roots)==(54 if kind=='full' else 31)
assert [x for x,h,n in roots]==(base/(kind+'-roots.txt')).read_text().splitlines()
count=re.findall(r'(?m)^checked: (\d+) items$',s)
assert len(count)==1 and int(count[0])==(117457 if kind=='full' else 20619)
if kind=='full':
    assert roots[0][1]=='e84c931bb1d2c615ef2a88c59e3d8b4261b48fa94fbffa2478c069f7bc1f49fc'
    assert roots[1][1]=='e40521fac0798c601527148e7d2180c5eb69607e75419517cda42eafbf1d7509'
receipt=''.join(h+' '+x+'\n' for x,h,n in roots)+fingerprint+' dependency-inventory\n'
expected=base/(kind+'-statements.sha256')
if len(sys.argv)>3 and sys.argv[3]=='--record':
    expected.write_text(receipt)
assert expected.read_text()==receipt
for x,h,n in roots: print(x,h,n,'dependencies, axioms: none')
print('Stock both kernels passed for all',len(roots),'named roots and',count[0],'items.')
