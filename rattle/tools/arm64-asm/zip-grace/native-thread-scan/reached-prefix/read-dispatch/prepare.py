import json,sys
from pathlib import Path
base=Path(sys.argv[1]).resolve()/'rattle/tools/arm64-asm/proofs/zip-read-args-check'
m=json.loads((base/'antt-project.json').read_text())
m['mounts']={k:str((base/v).resolve()) for k,v in m['mounts'].items()}
m['mounts'][m['name']]=str(base)
m['name']='CheckedIo'
Path('antt-project.json').write_text(json.dumps(m,indent=2)+'\n')
