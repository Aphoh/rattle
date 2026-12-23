from pathlib import Path
base=Path('src/Lib.antt')
template=Path(__file__).with_name('partial.template').read_text()
data=base.read_text().split("from RattlePruning.Pruned use IsPruned")[0]
names=Path('slice.tsv').read_text().splitlines()[1:]
assert len(names)==144
rows=''.join('  (record { function = refl; type = refl; impl = refl; thread_local = refl },\n' for i in names)
rows+='    tt'+')'*len(names)
imports,body=template.split('abbrev pub Same',1)
base.write_text(imports+data+'abbrev pub Same'+body.replace('ROWPAIRS',rows))
