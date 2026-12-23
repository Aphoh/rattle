from pathlib import Path
import json,sys,shutil
src = Path(sys.argv[1]).resolve()
proofs = src/'rattle/tools/arm64-asm/proofs'
here = Path.cwd()
projects = {'GraceZipReturnSlotSyscalls':proofs/'zip-return-slot-syscalls-check', 'GraceZipLinkRegister':proofs/'zip-link-register-check', 'GraceZipWholeSvc':proofs/'zip-svc-check'}
def read(directory):
    m=json.loads((directory/'antt-project.json').read_text())
    m['mounts']={k:str(here/k) if k in projects else str((directory/v).resolve()) for k,v in m['mounts'].items()}
    return m
for name,d in projects.items():
    if not Path(name).is_dir():shutil.copytree(d/'src',Path(name)/'src')
    (Path(name)/'antt-project.json').write_text(json.dumps(read(d),indent=2)+'\n')
d=proofs/'zip-native-attempt-check'
m=read(d)
m['mounts'][m['name']]=str(d)
m['name']='ReachedNative'
for name,di in projects.items():
    m['mounts'].update(read(di)['mounts'])
    m['mounts'][name]=str(here/name)
m['mounts']['ZipGraceThreadEntry']=str(here/'control')
Path('antt-project.json').write_text(json.dumps(m,indent=2)+'\n')
Path('control').mkdir(exist_ok=True)
Path('control/antt-project.json').write_text(json.dumps({'name':'ZipGraceThreadEntry', 'mounts':{x:m['mounts'][x] for x in ['std','native']},'native-extensions':['nat','char','string']},indent=2)+'\n')

