#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import re,sys
s=Path(sys.argv[1]).read_text()
assert re.findall('(?m)^kernel: (.*)$',s)==['new','proved']
assert s.count('4401 modules checked; not checked: 0 files with statements alone, 0 second files with the same items; not read: 0 other files')==2
assert 'checked: 106133 items' in s
assert s.endswith('passed\n')
roots=re.findall(r'-- content hash of the statement of "([^"]+)": ([0-9a-f]{64}); [^\n]+\n-- it rests on ([0-9]+) other items; [^\n]+; axioms: none',s)
base=Path(__file__).resolve().parent
expected=[line.split() for line in (base/'statements.sha256').read_text().splitlines()]
assert len(expected)==len(roots)==21
assert expected==[[h,x] for x,h,n in roots]
assert [x for x,h,n in roots]==(base/'roots.txt').read_text().splitlines()
assert roots[0][1]=='e84c931bb1d2c615ef2a88c59e3d8b4261b48fa94fbffa2478c069f7bc1f49fc'
assert roots[1][1]=='e40521fac0798c601527148e7d2180c5eb69607e75419517cda42eafbf1d7509'
for x,h,n in roots:print(x,h,n,'dependencies, axioms: none')
print('Stock both kernels passed for all 21 named roots and 106133 items.')

