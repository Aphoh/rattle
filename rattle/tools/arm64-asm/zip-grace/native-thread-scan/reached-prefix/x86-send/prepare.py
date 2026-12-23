import json
import shutil
import sys
from pathlib import Path

source, bundle = map(Path, sys.argv[1:])
rattle = source / "rattle"
work = Path.cwd()
mounts = {}
original_mounts = rattle / "build/mounts"
copied_mounts = work / "mounts"

shutil.copytree(original_mounts, copied_mounts, symlinks=True)
for path in copied_mounts.rglob("*.antt"):
    if path.is_symlink():
        target = (original_mounts / path.relative_to(copied_mounts)).resolve(strict=True)
        path.unlink()
        path.symlink_to(target)

for base in [original_mounts / "linux", original_mounts / "runtime_theory",
             original_mounts / "x86_processor", rattle / "compiler/backend/refinement/behavior/tests"]:
    project = json.loads((base / "antt-project.json").read_text())
    mounts.update({name: str((base / path).resolve()) for name, path in project["mounts"].items()})
mounts["RattleBehaviorTests"] = str(rattle / "compiler/backend/refinement/behavior/tests")
mounts["RattleThreads"] = str(work / "threads")
mounts["Rattle.linux_tests"] = str(work / "linux_tests")

def remap(name, path):
    if name == "RattleThreads":
        return str(work / "threads")
    if path.is_relative_to(original_mounts):
        return str(copied_mounts / path.relative_to(original_mounts))
    return str(path)

mounts = {name: remap(name, Path(path)) for name, path in mounts.items()}
for file in copied_mounts.glob("*/antt-project.json"):
    project = json.loads(file.read_text())
    original = original_mounts / file.parent.relative_to(copied_mounts)
    project["mounts"] = {name: remap(name, (original / path).resolve())
                         for name, path in project["mounts"].items()}
    file.write_text(json.dumps(project, indent=2) + "\n")

def write_project(path, name):
    project = {"name": name, "mounts": mounts, "native-extensions": ["nat", "char", "string"]}
    (path / "antt-project.json").write_text(json.dumps(project, indent=2) + "\n")

write_project(work, "X86HeldSend")
(root := work / "linux_tests/src/specs/Lemmas").mkdir(parents=True)
write_project(work / "linux_tests", "Mounted_linux_tests")
tests = rattle / "compiler/backend/refinement/linux/tests/lemmas"
reexports = {"Hanging": ("waits_if_any_may", "is_owed_a_reply"),
             "Run": (), "WrongFiles": ()}
for test, names in reexports.items():
    code = (tests / f"{test}.antt").read_text()
    for name in names:
        old = f"\n{name} :"
        assert code.count(old) == 1, name
        code = code.replace(old, f"\npub {name} :")
    (root / f"{test}.antt").write_text(code)
(work / "linux_tests/src/Lib.antt").write_text("pub mod specs\n")
(work / "linux_tests/src/specs.antt").write_text("pub mod Lemmas\n")
(work / "linux_tests/src/specs/Lemmas.antt").write_text(
    "".join(f"pub mod {name}\n" for name in ("Run", "WrongFiles", "Hanging")))

base = copied_mounts / "linux/src/specs/Lemmas"
(base / "AnyWorld.antt").symlink_to(rattle / "compiler/backend/refinement/linux/lemmas/AnyWorld.antt")
lib = base.with_suffix(".antt")
code = lib.read_text()
if lib.is_symlink():
    lib.unlink()
lib.write_text(code + "\npub mod AnyWorld\n")

for file, old, new in [
        ("Ask.antt", "  makes_request : (is_drained", "  unfoldable pub makes_request : (is_drained"),
        ("Phases.antt", "    pub enters_phase :", "    unfoldable pub enters_phase :"),
]:
    path = base / "Follows/Transfers" / file
    code = path.read_text()
    assert code.count(old) == 1, file
    path.unlink()
    path.write_text(code.replace(old, new))

(work / "src").mkdir()
shutil.copy2(bundle / "Waiting.antt", work / "src/Waiting.antt")
(work / "src/Lib.antt").write_text("pub mod Waiting\n")
# Load the exact native wrapper whose high-level proof consumes the shared runtime thread proof.
with (work / "src/Lib.antt").open("a") as lib:
    lib.write("use Rattle.linux.specs.Lemmas.Linked\n")
