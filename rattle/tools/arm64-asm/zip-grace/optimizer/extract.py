#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
p=Path('tools/arm64-asm/src/whole.rt')
src=p.read_text()
key='    apply::apply(&units, &[run], limits)'
assert src.count(key)==1
p.write_text(src.replace(key,'''    fs::write("source.terms", terms::of_crates(&units).as_bytes())
        .map_err(|e| format!("source.terms: {e}"))?;
    let witness = [
        Unit::new(run.sources().to_vec(), run.declarations().to_vec()),
        Unit::new(run.changed().to_vec(), Vec::new()),
        Unit::new(run.exposed().to_vec(), Vec::new()),
    ];
    fs::write("rewrite.terms", terms::of_crates(&witness).as_bytes())
        .map_err(|e| format!("rewrite.terms: {e}"))?;
    let mut references = String::new();
    for id in run.mentioned() {
        references.push_str(&format!("{}\\n", id.to_bits()));
    }
    fs::write("mentioned.txt", references.as_bytes())
        .map_err(|e| format!("mentioned.txt: {e}"))?;
'''+key))
