import json
import sys
from pathlib import Path

bundle = Path(__file__).resolve().parent
source = Path(sys.argv[1]).resolve(strict=True)
projects = source / "rattle/tools/arm64-asm/proofs"
optimizer = projects / "zip-optimizer-check"
image = projects / "zip-image-check"
mounts = {}
for project in (image, optimizer):
    cfg = json.loads((project / "antt-project.json").read_text())
    for name, path in cfg["mounts"].items():
        mounts[name] = str((project / path).resolve())
mounts["ZipGraceOptimizer"] = str(optimizer)
mounts["ZipGraceImage"] = str(image)
for name, extra in (
        ("FrozenStaticPlacement", {}),
        ("FrozenStaticZeroInit", {"FrozenStaticPlacement": str(bundle / "FrozenStaticPlacement")}),
        ("FrozenStaticFileInit", {
            "FrozenStaticPlacement": str(bundle / "FrozenStaticPlacement"),
            "FrozenStaticZeroInit": str(bundle / "FrozenStaticZeroInit"),
        }),
):
    cfg = dict(name=name, mounts=mounts | extra, **{"native-extensions": ["nat", "char", "string"]})
    (bundle / name / "antt-project.json").write_text(json.dumps(cfg, indent=2) + "\n")

