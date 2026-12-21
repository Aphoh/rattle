#!/usr/bin/env python3
"""Test-only instrumentation for the pinned PR27 standalone arm64-asm build."""
from pathlib import Path
import hashlib, shutil
root = Path('tools/arm64-asm')
whole = root / 'src/whole.rt'
if hashlib.sha256(whole.read_bytes()).hexdigest() != '04e6dc7444619b847dfcdf00091077a816867238f8fd023ea55fd3e1355b1b0e':
    raise ValueError('unexpected PR27 whole.rt')
for source in ['compiler/cli/src/mir_file.rt','compiler/cli/listing/src/terms.rt']:
    shutil.copyfile(source, root / 'src/whole' / Path(source).name)
def replace(path, old, new):
    source = path.read_text()
    if source.count(old) != 1:
        raise ValueError(old)
    path.write_text(source.replace(old,new))
replace(root / 'BUILD.bazel','    deps = [','''    deps = [
        "//compiler/antt",
        "//compiler/proving/quote",''')
replace(whole,'mod arithmetic;', '''mod arithmetic;
mod mir_file;
mod terms;''')
replace(whole,'    let units = optimize(b)?;', '''    let optimized = optimize(b)?;
    let bytes = mir_file::to_bytes(optimized, &[], entry, CompilationConfig::default());
    fs::write("complete.mir", &bytes).map_err(|e| format!("complete.mir: {e}"))?;
    let loaded = fs::read("complete.mir").map_err(|e| format!("complete.mir: {e}"))?;
    if bytes != loaded {
        return Err("capture differs from emitted MIR".to_string());
    }
    let Ok(file) = encoding::from_bytes::<mir_file::MirFile>(loaded.as_slice()) else {
        return Err("failed to decode complete MIR".to_string());
    };
    if encoding::to_bytes(&file) != bytes {
        return Err("MIR did not round trip".to_string());
    }
    let ((_, captured_main), (crates, _)) = file;
    if captured_main != entry {
        return Err("entry changed".to_string());
    }
    let units = crates.into_vec();
    let printed = terms::of_crates(&units);
    fs::write("complete.terms", printed.as_bytes()).map_err(|e| format!("complete.terms: {e}"))?;
    println!("complete main {:016x} units {}", entry.to_bits(), units.len());''')
replace(whole,'            functions.insert(def.id(), def);','''            if functions.insert(def.id(), def).is_some() {
                return Err("duplicate optimized function".to_string());
            }
            println!("item {:016x} {}", def.id().to_bits(), def.name().as_str());''')
