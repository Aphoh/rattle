from pathlib import Path
import json
import sys

source = Path(sys.argv[1]).resolve()
project = Path(sys.argv[2]).resolve()
repository = source / "rattle/tools/arm64-asm/proofs/zip-exit-check"
cfg = json.loads((repository / "antt-project.json").read_text())
cfg["name"] = "FrozenLocalSigaction"
cfg["mounts"] = {k: str((repository / rel).resolve()) for k, rel in cfg["mounts"].items()}
(project / "antt-project.json").write_text(json.dumps(cfg, indent=2) + "\n")

