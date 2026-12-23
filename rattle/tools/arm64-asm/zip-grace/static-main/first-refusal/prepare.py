from pathlib import Path
import json

source = Path("source").resolve()
proofs = source / "rattle/tools/arm64-asm/proofs"
p = proofs / "zip-exit-check"
base = json.loads((p / "antt-project.json").read_text())
mounts = {k: str((p / rel).resolve()) for k, rel in base["mounts"].items()}
mounts["ZipGraceExit"] = str(p)
mounts["ZipGraceHeapMapRefusal"] = str(proofs / "zip-heap-map-refusal-check")
for name, directory in [("FrozenRefusalMain", "refusal-entry"), ("FrozenFirstRefusal", "transport")]:
    decl = dict(base, name=name, mounts=dict(mounts))
    if name == "FrozenFirstRefusal":
        decl["mounts"]["FrozenRefusalMain"] = str(Path("refusal-entry").resolve())
    (Path(directory) / "antt-project.json").write_text(json.dumps(decl, indent=2) + "\n")

