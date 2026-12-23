import hashlib,re,sys
from pathlib import Path
here=Path(sys.argv[1])
data=Path(sys.argv[2]).read_text()
lines=data.splitlines()
assert 'kernel: new' in lines and 'kernel: proved' in lines and 'passed' in lines
assert all(x.endswith('axioms: none') for x in lines if 'axioms:' in x)
found=re.findall(r'^-- content hash of the statement of "([^"]+)": ([0-9a-f]+); [^\n]*\n-- it rests on [^\n]*; axioms: none$',data,re.M)
assert [k for k,h in found]==(here/'roots.txt').read_text().splitlines()
prior_entries=[l.split() for l in (here/'prior-statement-hashes.txt').read_text().splitlines()]
prior=[(h,k) for h,k in prior_entries if k != 'dependency-inventory']
assert len(prior)==72
assert all(dict(found)[k]==h for h,k in prior)
def inventory(text):
    hashes=sorted({line for line in text.splitlines() if line.startswith('-- content hash of "')})
    return len(hashes),hashlib.sha256(('\n'.join(hashes)+'\n').encode()).hexdigest()
mark='-- content hash of the statement of "'+prior[-1][1]+'"'
before=inventory(data.split(mark,1)[0])
assert before[1]==dict((k,h) for h,k in prior_entries)['dependency-inventory']
print('Both kernels passed.',next(x for x in lines if x.startswith('checked:')),len(found),'named roots without axioms.')
print('Previous statement hashes preserved:',len(prior))
print('Previous dependency inventory preserved:',*before)
print('Unique dependency hash inventory:',*inventory(data))
for k,h in found[len(prior):]:print(h,k)
