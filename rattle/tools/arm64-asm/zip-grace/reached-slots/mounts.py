from pathlib import Path
import json,sys
src_root = Path(sys.argv[1])/'rattle/compiler/backend/refinement/threads'
m = json.loads((src_root/'antt-project.json').read_text())
m['mounts'] = {k:str((src_root/v).resolve()) for k,v in m['mounts'].items()}
Path('threads/antt-project.json').write_text(json.dumps(m,indent=2)+'\n')
m['mounts'][m['name']] = str(Path('threads').resolve())
m['name']='ReachedSlots'
Path('antt-project.json').write_text(json.dumps(m,indent=2)+'\n')
