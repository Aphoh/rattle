from pathlib import Path
import json,sys,shutil
src=Path(sys.argv[1]).resolve()/'rattle/compiler/backend/refinement/threads'
m=json.loads((src/'antt-project.json').read_text())
m['mounts']={k:str((src/v).resolve()) for k,v in m['mounts'].items()}
Path('antt-project.json').write_text(json.dumps(m,indent=2)+'\n')
shutil.copytree(src/'src', 'src')
