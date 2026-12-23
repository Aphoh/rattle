from pathlib import Path
import json
import sys

entry = Path(sys.argv[2]).resolve()
projects = Path(sys.argv[1]).resolve() / "rattle/tools/arm64-asm/proofs"
exits = projects / "zip-exit-check"
config = json.loads((exits / "antt-project.json").read_text())
config["name"] = "FrozenRefusalMain"
mounts = {name: str((exits / path).resolve()) for name, path in config["mounts"].items()}
mounts["ZipGraceExit"] = str(exits)
mounts["ZipGraceHeapMapRefusal"] = str(projects / "zip-heap-map-refusal-check")
config["mounts"] = mounts
(entry / "antt-project.json").write_text(json.dumps(config, indent=2) + "\n")

