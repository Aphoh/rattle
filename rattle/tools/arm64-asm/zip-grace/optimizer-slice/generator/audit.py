#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import re,sys,hashlib
from pathlib import Path
branch=sys.argv[1]
here=Path(__file__).resolve().parents[1]
roots=(here/branch/'roots.txt').read_text().splitlines()
n={'base':20449,'extension':20477}[branch]
data=Path(sys.argv[2]).read_text()
lines=data.splitlines()
if not all(x in lines for x in ['kernel: new','kernel: proved',f'checked: {n} items','passed']):
    raise SystemExit('stock kernel status or count mismatch')
seen=re.findall(r'^-- content hash of the statement of "([^"]+)": ([0-9a-f]+); [^\n]*\n-- it rests on [^\n]*; axioms: none$',data,re.M)
if [x[0] for x in seen] != roots or not all(x.endswith('axioms: none') for x in lines if 'axioms:' in x):
    raise SystemExit('root or axiom mismatch')
hashes=sorted(set(x for x in lines if x.startswith('-- content hash of "')))
print(f'Both kernels passed. {n} items. {len(roots)} named roots without axioms.')
print('Dependency hash inventory (sorted unique --hashes lines)')
print(len(hashes),hashlib.sha256(('\n'.join(hashes)+'\n').encode()).hexdigest())
for root,h in seen: print(h,root)

