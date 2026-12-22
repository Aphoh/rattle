#!/usr/bin/env python3
from pathlib import Path
import re,sys
s=Path(sys.argv[1]).read_text()
assert re.findall('(?m)^kernel: (.*)$',s)==['new','proved']
assert s.count('4338 modules checked; not checked: 0 files with statements alone, 0 second files with the same items; not read: 0 other files')==2
assert 'checked: 103691 items' in s
assert s.endswith('passed\n')
roots=re.findall(r'-- content hash of the statement of "([^"]+)": ([0-9a-f]{64}); [^\n]+\n-- it rests on ([0-9]+) other items; [^\n]+; axioms: none',s)
expected=['Program.whole_releases','Program.theorem','ZipGraceOptimizer.ProjectedSelection.source_prunes_to_projection','ZipGraceOptimizer.InputVerdict.verdict_at_input','ZipGraceOptimizer.Drop.limits']+['GraceZipVerdict.'+name for name in ['entry_bodies_agree','statics_agree','bound_correct','bound_whole','original_at_input','tame','matching_0','all_items_agree','actual_prunes']]
assert [x for x,h,n in roots]==expected
assert roots[0][1]=='e84c931bb1d2c615ef2a88c59e3d8b4261b48fa94fbffa2478c069f7bc1f49fc'
assert roots[1][1]=='e40521fac0798c601527148e7d2180c5eb69607e75419517cda42eafbf1d7509'
for x,h,n in roots:
    print(x,h,n,'dependencies, axioms: none')
print('Stock both kernels passed for all 14 named roots and 103691 items.')

