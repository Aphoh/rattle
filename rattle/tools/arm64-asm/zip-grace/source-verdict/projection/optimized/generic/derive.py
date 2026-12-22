#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
from textwrap import indent
import json
p=Path('../src/Lib.antt').read_text()
pre=p[p.index('from ZipGraceOptimizer.Mir6 use item581'):p.index('abbrev pub Under')]
pre+="""
from TableInlining use original_id, expanded, forward, under_bound, placed_at_offset, prefix, suffix
from ZipGraceOptimizer.CopyRows use Checked
from ZipGraceOptimizer.Result use initial
from RattleMirOptimizer.Copying use Instances
from RattleLanguage.Syntax use Static
from std.List use List

mod _ (inventory : List Static) (instance_map : Instances) where
  abbrev placed : Program
  placed = record initial { statics = inventory }
"""
part=p[p.index('abbrev pub offers'):p.index('pub table_row')]
part+=p[p.index('pub table_row'):p.index('abbrev pub after_table_ids')].replace('pub table_row : Row original_id','pub derives : Derived compacted picked (plain_callee original_id) result').replace('table_row =','derives =').replace('(result, refl, after_copying','after_copying').replace('finish_check)','finish_check')
part=part.replace('compacted','placed').replace('picked','instance_map')
s=pre+indent(part,'  ')+"""
pub compacted_table : Row original_id
compacted_table = (result, refl, derives compacted.statics picked)

pub initial_table : Checked original_id
initial_table = record {
    old = original;
    new = result;
    before = refl;
    after = refl;
    derive = derives initial.statics;
}
"""
Path('src').mkdir(exist_ok=True)
Path('src/Lib.antt').write_text(s)
m=json.loads(Path('../antt-project.json').read_text())
m['mounts']['TableInlining']=str(Path('..').resolve())
m['name']='GenericInlining'
Path('antt-project.json').write_text(json.dumps(m,indent=2)+'\n')

