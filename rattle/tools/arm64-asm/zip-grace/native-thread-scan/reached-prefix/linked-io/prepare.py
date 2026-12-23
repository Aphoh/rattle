from pathlib import Path
import sys,json,shutil,os
root=Path(sys.argv[1]).resolve()
proof=root/'rattle/tools/arm64-asm/proofs'
dirs={'Arm64':proof, 'Arm64Refinement':proof/'refinement', 'ZipReadStub':proof/'read-stub-check', 'ZipGraceReadArgs':proof/'zip-read-args-check', 'RattleThreads':root/'rattle/compiler/backend/refinement/threads'}
isolated=set(dirs)
discovered=dict(dirs)
stack=list(dirs.values())
edges={}
while stack:
 base=stack.pop()
 links=json.loads((base/'antt-project.json').read_text()).get('mounts',{})
 edges[base]=set(links)
 for k,v in links.items():
    if k in discovered: continue
    path=(base/v).resolve()
    if (path/'antt-project.json').is_file():
        discovered[k]=path
        stack.append(path)
while True:
 more={k:path for k,path in discovered.items() if k not in dirs and edges[path].intersection(dirs)}
 if not more:break
 dirs.update(more)
canonical={}
for k,b in dirs.items():canonical.setdefault(b,k)
def setup(base):
    proj=json.loads((base/'antt-project.json').read_text())
    proj['mounts']={k:str(Path.cwd()/canonical[dirs[k]] if k in dirs else (base/v).resolve()) for k,v in proj['mounts'].items()}
    return proj
for key,base in dirs.items():
    p=Path(key)
    if not p.is_dir():
        if key in isolated:shutil.copytree(base/'src',p/'src')
        else:
            shutil.copytree(base/'src',p/'src',symlinks=True)
    if key not in isolated:
        for file in (p/'src').rglob('*'):
            if file.is_symlink() and not file.is_absolute():
                dest=(base/file.relative_to(p)).resolve()
                file.unlink()
                file.symlink_to(dest)
    (p/'antt-project.json').write_text(json.dumps(setup(base),indent=2)+'\n')
m=setup(dirs['ZipGraceReadArgs'])
m['mounts']['ZipGraceReadArgs']=str(Path.cwd()/'ZipGraceReadArgs')
m['name']='CheckedIo'
Path('antt-project.json').write_text(json.dumps(m,indent=2)+'\n')
p=Path('ZipGraceChecksumBlock')
(p/'src').mkdir(parents=True,exist_ok=True)
(p/'src/Lib.antt').write_text('pub mod FrozenRuntimeSymbols\n')
shutil.copyfile(proof/'zip-checksum-block-check/src/FrozenRuntimeSymbols.antt',p/'src/FrozenRuntimeSymbols.antt')
(p/'antt-project.json').write_text(json.dumps(dict(m,name=p.name),indent=2)+'\n')
m['mounts'][p.name]=str(p.resolve())
Path('antt-project.json').write_text(json.dumps(m,indent=2)+'\n')
