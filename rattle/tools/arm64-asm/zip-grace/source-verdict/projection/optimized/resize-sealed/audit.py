import hashlib,re,sys
from pathlib import Path
here=Path(sys.argv[1])
data=Path(sys.argv[2]).read_text()
lines=data.splitlines()
assert 'kernel: new' in lines and 'kernel: proved' in lines and 'passed' in lines
assert all(x.endswith('axioms: none') for x in lines if 'axioms:' in x)
found=re.findall(r'^-- content hash of the statement of "([^"]+)": ([0-9a-f]+); [^\n]*\n-- it rests on [^\n]*; axioms: none$',data,re.M)
assert [k for k,h in found]==(here/'roots.txt').read_text().splitlines()
prior_entries=[l.split() for l in (here/'original-statements.sha256').read_text().splitlines()]
prior=[(h,k) for h,k in prior_entries if k != 'dependency-inventory']
assert len(prior)==54
assert all(dict(found)[k]==h for h,k in prior)
dependency_marker='-- content hash of the statement of "'+prior[-1][1]+'"'
before=data.split(dependency_marker,1)[0]
previous_hashes=sorted({l for l in before.splitlines() if l.startswith('-- content hash of "')})
previous_digest=hashlib.sha256(('\n'.join(previous_hashes)+'\n').encode()).hexdigest()
assert previous_digest==dict((k,h) for h,k in prior_entries)['dependency-inventory']
print('Both kernels passed.',next(x for x in lines if x.startswith('checked:')),len(found),'named roots without axioms.')
print('Previous statement hashes preserved:',len(prior))
print('Previous dependency inventory preserved:',len(previous_hashes),previous_digest)
hashes=sorted({l for l in lines if l.startswith('-- content hash of "')})
print('Unique dependency hash inventory:',len(hashes),hashlib.sha256(('\n'.join(hashes)+'\n').encode()).hexdigest())
for k,h in found[len(prior):]:print(h,k)
