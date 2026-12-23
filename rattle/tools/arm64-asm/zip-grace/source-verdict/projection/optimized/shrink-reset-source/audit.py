import re,sys,hashlib
from pathlib import Path
roots=Path(sys.argv[1]).read_text().splitlines()
expected=int(sys.argv[2])
data=Path(sys.argv[3]).read_text()
lines=data.splitlines()
assert all(x in lines for x in ('kernel: new','kernel: proved',f'checked: {expected} items','passed'))
found=re.findall(r'^-- content hash of the statement of "([^"]+)": ([0-9a-f]+); [^\n]*\n-- it rests on [^\n]*; axioms: none$',data,re.M)
assert [r for r,_ in found] == roots
assert all(x.endswith('axioms: none') for x in lines if 'axioms:' in x)
inventory=sorted({line for line in lines if line.startswith('-- content hash of "')})
print(f'Both kernels passed. {expected} items. {len(roots)} named roots without axioms.')
print(hashlib.sha256(('\n'.join(inventory)+'\n').encode()).hexdigest(),len(inventory))
for name,digest in found:print(digest,name)
