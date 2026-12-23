from pathlib import Path
import shutil
out=Path('negative')
out.mkdir()
shutil.copytree('src',out/'src')
shutil.copyfile('antt-project.json',out/'antt-project.json')
f=out/'src/Finish.antt'
s=f.read_text()
a=s.index('arranged = ')
b=s.index('\nabbrev pub middle',a)
body=s[a:b]
needle='(M.exit 0)'
assert body.count(needle)==1
f.write_text(s[:a]+body.replace(needle,'(M.exit 1)',1)+s[b:])
