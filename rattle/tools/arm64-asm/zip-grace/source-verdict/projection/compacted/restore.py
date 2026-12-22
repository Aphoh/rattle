#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Build or restore a byte-for-byte update from the checked projection closure."""
from pathlib import Path
import hashlib,shutil,sys

def inventory(directory):
    result={}
    for f in sorted(Path(directory).glob('*.oantt')):
        with f.open('rb') as source:
            assert source.readline()==b'--@ antt-checked 98\n'
            name=source.readline().decode().strip().split(' ',2)[-1]
            count=int(source.readline().decode().strip().split(' ',2)[-1])
        assert name not in result
        result[name]=(f,count)
    return result

def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
old=inventory("combined")
assert len(old)==4338 and sum(n for _,n in old.values())==101704
if sys.argv[1:]==["--pack"]:
    new=inventory("joined")
    assert len(new)==4401 and set(old)<=set(new)
    Path('delta').mkdir()
    with open("module-order.tsv","w") as manifest:
        for name,(path,count) in new.items():
            print(path.name,name,sep='\t',file=manifest)
            if name not in old or digest(path)!=digest(old[name][0]):
                shutil.copyfile(path,Path("delta")/path.name)
delta=inventory("delta")
assert len(delta.keys()-old.keys())==63 and len(old.keys()&delta.keys())==20
assert all(old[m][1]<delta[m][1] for m in old.keys()&delta.keys())
full={**old,**delta}
assert len(full)==4401 and sum(n for _,n in full.values())==104143
if sys.argv[1:]==["--pack"]:sys.exit(0)
assert len(sys.argv)==1
out=Path("joined")
out.mkdir()
for line in Path("module-order.tsv").read_text().splitlines():
    filename,name=line.split('\t')
    assert Path(filename).name==filename and filename.endswith('.oantt')
    src,_=full.pop(name)
    shutil.copyfile(src,out/filename)
assert not full

