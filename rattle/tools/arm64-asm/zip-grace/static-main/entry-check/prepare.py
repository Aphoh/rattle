from pathlib import Path
import json
import sys

root = Path(sys.argv[1]).resolve()
placement = Path(sys.argv[2]).resolve()
work = Path(__file__).resolve().parent
proofs = root / "rattle/tools/arm64-asm/proofs"
mounts = {}
for project in (proofs / "zip-exit-check",):
    cfg = json.loads((project / "antt-project.json").read_text())
    for name, rel in cfg["mounts"].items():
        mounts[name] = str((project / rel).resolve())
mounts["ZipGraceExit"] = str(proofs / "zip-exit-check")
for name in ("FrozenStaticPlacement", "FrozenStaticZeroInit", "FrozenStaticFileInit"):
    mounts[name] = str(placement / name)
config = dict(name="FrozenStaticMain", mounts=mounts, **{"native-extensions": ["nat", "char", "string"]})
(work / "antt-project.json").write_text(json.dumps(config, indent=2) + "\n")

