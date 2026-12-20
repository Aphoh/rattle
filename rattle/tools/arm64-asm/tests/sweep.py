#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Build every program_test under tests/ with the ARM64 backend, run it under
qemu-aarch64-static and check its status and output as Bazel would.

usage: sweep.py [LABEL_SUBSTRING...]

ARM64_LIBRARY is the library artifact directory (default build/arm64-test),
SWEEP_OUT the work directory, whose LABEL.json results are reused if present,
SWEEP_BUILD_TIMEOUT the seconds each build step may take (default 900),
SWEEP_RUN_TIMEOUT the seconds each program may run (default 180).
SWEEP_PHASE=build only builds; SWEEP_PHASE=run runs what was built, so the
work directory can be built here and run on an AArch64 machine, there with
SWEEP_EXEC= (empty; the default runs programs with qemu-aarch64-static).
Programs with C or Rust dependencies are in ffi.sh, and processor-specific ones
can't run here."""
import os, sys, json, glob, subprocess, collections, concurrent.futures as cf, shutil
R = os.path.realpath(os.path.join(os.path.dirname(__file__), "../../.."))
T = R + "/tools/arm64-asm/tests"
LIB = os.environ.get("ARM64_LIBRARY", R + "/build/arm64-test")
OUT = os.environ.get("SWEEP_OUT", R + "/build/arm64-sweep")
BUILD_TIMEOUT = int(os.environ.get("SWEEP_BUILD_TIMEOUT", 900))
RUN_TIMEOUT = int(os.environ.get("SWEEP_RUN_TIMEOUT", 180))
PHASE = os.environ.get("SWEEP_PHASE", "all")
EXEC = os.environ.get("SWEEP_EXEC", "qemu-aarch64-static")
os.makedirs(OUT, exist_ok=True)
LIBCRATES = ["core", "os", "access", "global", "alloc", "heap", "std"]
targets = {}  # label -> dict(kind, pkg, kw)
class G(dict):
    def __missing__(s, k): return lambda *a, **kw: None
for d, _, fs in os.walk(R):
    if "BUILD.bazel" not in fs or "/build/" in d + "/" or "/.git" in d: continue
    rel = os.path.relpath(d, R)
    def mk(kind):
        def f(name, **kw): targets[f"{rel}:{name}"] = dict(kind=kind, pkg=rel, name=name, kw=kw)
        return f
    g = G(load=lambda *a, **kw: None, program_test=mk("test"), rattle_library=mk("lib"), rattle_binary=mk("bin"), cc_library=mk("cc"), genrule=mk("genrule"),
          glob=lambda *a, **kw: [], select=lambda d: list(d.values())[0], Label=lambda x: x, PANICKED=132, OVERFLOWED=133)
    try: exec(open(d + "/BUILD.bazel").read(), g)
    except Exception as e: pass
def norm(label, pkg):
    label = str(label)
    if label.startswith(":"): return f"{pkg}:{label[1:]}"
    label = label.lstrip("@")
    if label.startswith("rattle//"): label = label[6:]
    label = label.lstrip("/")
    if ":" in label: return label
    return f"{label}:{label.rsplit('/', 1)[-1]}"
def root(t):
    kw, pkg = t["kw"], t["pkg"]
    if "root" in kw: return f"{R}/{pkg}/{kw['root']}"
    stem = "src/main" if t["kind"] != "lib" else "src/lib"
    for ext in (".rs", ".rt"):
        if os.path.exists(f"{R}/{pkg}/{stem}{ext}"): return f"{R}/{pkg}/{stem}{ext}"
    return None
def deps(lab):
    t = targets[lab]
    return [norm(x, t["pkg"]) for x in t["kw"].get("deps", [])]
def run(cmd, timeout=None, **k):
    # A timeout stops the whole process group, so no compiler outlives its wrapper.
    with subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                          errors="replace", start_new_session=True, **k) as p:
        try:
            out, err = p.communicate(timeout=timeout)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, 9)
            p.communicate()
            raise
        return subprocess.CompletedProcess(cmd, p.returncode, out, err)
def one(lab):
    w = OUT + "/" + lab.replace("/", "_").replace(":", "__")
    if os.path.exists(w + ".json"):
        r = json.load(open(w + ".json"))
        if r["phase"] != "built" or PHASE == "build": return r
    try: r = one_(lab)
    except Exception as e: r = dict(lab=lab, phase="harness", err=repr(e))
    json.dump(r, open(w + ".json", "w"))
    return r
def build(lab):
    t = targets[lab]; kw = t["kw"]
    w = OUT + "/" + lab.replace("/", "_").replace(":", "__")
    shutil.rmtree(w, ignore_errors=True); os.makedirs(w + "/scratch")
    for f in glob.glob(LIB + "/*"):
        if f.endswith((".interface", ".codegen-interface", ".rtb")): os.symlink(f, w + "/" + os.path.basename(f))
    order, seen = [], set()
    def visit(l):
        if l in seen: return
        seen.add(l)
        if l.startswith("library/") and l.split(":")[1] in LIBCRATES: return
        if l not in targets: raise KeyError(l)
        for d in deps(l): visit(d)
        if root(targets[l]): order.append(l)
    try: visit(lab)
    except KeyError as e: return dict(lab=lab, phase="graph", err=f"unknown dep {e}")
    local, shims = [], []
    for l in order:
        n = targets[l]["name"]
        opts = []
        for d in ["library/core:core"] + deps(l):
            dn = d.split(":")[1]
            if os.path.exists(f"{w}/{dn}.interface") or d in order:
                opts += ["--interface", f"{w}/{dn}.interface", "--codegen-interface", f"{w}/{dn}.codegen-interface"]
        ck = targets[l]["kw"]
        libs = LIBCRATES + [targets[o]["name"] for o in order[:order.index(l) + 1] if o.startswith("library/")]
        for f in ck.get("crate_features", []): opts += ["--feature", f"{n}/{f}"]
        if ck.get("debug_assertions", True) is False: opts += ["--no-debug-assertions", n]
        if ck.get("crate_edition"): opts += ["--edition", f"{n}/{ck['crate_edition']}"]
        for k, v in ck.get("crate_env", {}).items(): opts += ["--env", f"{n}/{k}={v}"]
        for step in ["interface", "codegen-interface", "bodies"]:
            p = run([T + "/rattle-aarch64", step, "--library-crates", ",".join(libs),
                     "--crate-name", n, "--output", f"{w}/{n}.{step}"] + opts + [root(targets[l])], env=os.environ | {"RATTLE": R + "/build/rattle"}, timeout=BUILD_TIMEOUT)
            if p.returncode: return dict(lab=lab, phase=f"front:{step}", err=(p.stderr or p.stdout)[-1500:])
        if "cc_deps" in ck or "rust_deps" in ck:
            p = run([T + "/rattle-aarch64", "shims", "--library-crates", ",".join(libs), "--crate-name", n,
                     "--output", f"{w}/{n}.shims.rs"] + opts + [root(targets[l])], env=os.environ | {"RATTLE": R + "/build/rattle"}, timeout=BUILD_TIMEOUT)
            if p.returncode: return dict(lab=lab, phase="front:shims", err=(p.stderr or p.stdout)[-1500:])
            p = run(["rustc", "--edition", "2024", "--crate-type", "rlib", "--crate-name", f"{n}_shims", "--target", "aarch64-unknown-linux-gnu",
                     "-O", "-o", f"{w}/lib{n}_shims.rlib", f"{w}/{n}.shims.rs"])
            if p.returncode: return dict(lab=lab, phase="shims", err=p.stderr[-1500:])
            shims.append(f"{n}_shims")
        os.replace(f"{w}/{n}.bodies", f"{w}/{n}.rtb")
        local.append(f"{w}/{n}.rtb")
    cobjs = []
    for l in order:
        for c in targets[l]["kw"].get("cc_deps", []):
            ct = targets[norm(c, targets[l]["pkg"])]
            for src in ct["kw"].get("srcs", []):
                if not src.endswith(".c"): continue
                o = f"{w}/{ct['name']}_{os.path.basename(src)[:-2]}.o"
                p = run(["aarch64-linux-gnu-gcc", "-O0", "-fno-pie", "-c", "-o", o, f"{R}/{ct['pkg']}/{src}"])
                if p.returncode: return dict(lab=lab, phase="cc", err=p.stderr[-1500:])
                cobjs.append(o)
    for g in [x for x in targets.values() if x["kind"] == "genrule" and x["pkg"] == t["pkg"]]:
        cmd = g["kw"]["cmd"]
        for o in g["kw"].get("outs", []): cmd = cmd.replace(f"$(location {o})", f"{w}/gen_{o}")
        p = run(["bash", "-c", cmd])
        if p.returncode: return dict(lab=lab, phase="harness", err="genrule " + p.stderr[-500:])
    if shims:
        open(f"{w}/all_shims.rs", "w").write("".join(f"extern crate {c};\n" for c in shims))
        p = run(["rustc", "--edition", "2024", "--crate-type", "staticlib", "--crate-name", "all_shims", "--target", "aarch64-unknown-linux-gnu",
                 "-O", "-L", f"dependency={w}"] + [a for c in shims for a in ("--extern", f"{c}={w}/lib{c}.rlib")] + ["-o", f"{w}/liball_shims.a", f"{w}/all_shims.rs"])
        if p.returncode: return dict(lab=lab, phase="shims", err=p.stderr[-1500:])
        cobjs.append(f"{w}/liball_shims.a")
    main = local.pop()
    ss = ["--stack-size", str(kw["stack_size"])] if kw.get("stack_size") else []
    ss += ["--foreign-stack", str(kw["foreign_stack"])] if kw.get("foreign_stack") else []
    ss += ["--table-space", str(kw["table_space"])] if kw.get("table_space") else []
    p = run([R + "/tools/arm64-asm/arm64", "--whole"] + ss + ["-o", w + "/prog", main] + local[::-1] + [f"{LIB}/{c}.rtb" for c in LIBCRATES] + cobjs, timeout=BUILD_TIMEOUT)
    if p.returncode: return dict(lab=lab, phase="codegen", err=(p.stderr or p.stdout)[-1500:])
    return None
def one_(lab):
    t = targets[lab]; kw = t["kw"]
    w = OUT + "/" + lab.replace("/", "_").replace(":", "__")
    if PHASE == "run" and not os.path.exists(w + ".json"): return dict(lab=lab, phase="unbuilt")
    if PHASE != "run" or not os.path.exists(w + "/prog"):
        err = build(lab)
        if err: return err
    if PHASE == "build": return dict(lab=lab, phase="built")
    shutil.rmtree(w + "/scratch", ignore_errors=True); os.makedirs(w + "/scratch")
    lim = "".join(f"ulimit {x} || exit 99\n" for x in kw.get("ulimits", ["-s 8192"]))
    var = " ".join(f"{k}='{v}'" for k, v in kw.get("variables", {}).items())
    args = " ".join(f"'{a}'" for a in kw.get("arguments", [])) or w + "/scratch"
    gen = lambda f: f"{w}/gen_{f.lstrip(':')}" if os.path.exists(f"{w}/gen_{f.lstrip(':')}") else f"{R}/{t['pkg']}/{f.lstrip(':')}"
    inp = gen(kw["input"]) if kw.get("input") else "/dev/null"
    sh = f"{lim}env {var} {EXEC} {w}/prog {args} < {inp} > {w}/actual 2> {w}/stderr"
    if kw.get("signal"):
        sh += f" &\nwhile [ ! -s {w}/actual ] && kill -0 $!; do sleep 0.01; done\nkill -{kw['signal']} $!\nwait $!"
    try: p = run(["bash", "-c", sh], cwd=w + "/scratch", timeout=RUN_TIMEOUT)
    except subprocess.TimeoutExpired: return dict(lab=lab, phase="timeout", err="")
    status = p.returncode
    want = kw.get("status", 0)
    of = gen(kw["output"]) if kw.get("output") else None
    if of and not os.path.exists(of): of = None; nooutput = True
    else: nooutput = False
    exp = open(of, "rb").read() if of else b""
    got = open(w + "/actual", "rb").read()
    ok = status == want and (got == exp or nooutput)
    return dict(lab=lab, phase="ok" if ok else "run", status=status, want=want, outok=got == exp,
                err="" if ok else open(w + "/stderr", errors="replace").read()[-600:])
progs = [l for l, t in targets.items() if t["kind"] == "test" and t["pkg"].startswith("tests/") and l.split(":")[0] == t["pkg"]]
skip = {}
sel = []
for l in progs:
    kw = targets[l]["kw"]
    if kw.get("cc_deps") or kw.get("rust_deps"): skip[l] = "foreign (ffi.sh)"
    elif kw.get("processor"): skip[l] = "processor"
    elif not root(targets[l]): skip[l] = "no root"
    elif "." in targets[l]["name"]: skip[l] = "variant"
    else: sel.append(l)
if len(sys.argv) > 1: sel = [l for l in sel if any(a in l for a in sys.argv[1:])]
print(len(progs), "programs,", len(sel), "selected,", collections.Counter(skip.values()), flush=True)
res = []
with cf.ThreadPoolExecutor(int(os.environ.get("SWEEP_JOBS", os.cpu_count()))) as ex:
    for r in ex.map(one, sel):
        res.append(r)
        if r["phase"] not in ("ok", "unbuilt"): print(r["lab"], r["phase"], r.get("status"), r.get("want"), r.get("err", "").strip().splitlines()[-1:], flush=True)
json.dump(dict(res=res, skip=skip), open(OUT + "/results.json", "w"), indent=1)
print(collections.Counter(r["phase"] for r in res if r["phase"] != "unbuilt"))
