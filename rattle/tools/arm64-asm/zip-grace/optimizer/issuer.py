#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Issue existing MIR optimizer copy proof terms against two independently quoted tables."""
import gzip
from pathlib import Path
import re
import sys

def parse(src):
    stream = iter(re.findall(r'\(|\)|[^\s()]+',src))
    def node():
        op = next(stream)
        if op != '(':
            return [op]
        left = node()
        right = node()
        if next(stream) != ')':
            raise ValueError("bad application")
        return left + [right]
    tree = node()
    if next(stream,None) is not None:
        raise ValueError("trailing input")
    return tree

def elements(xs):
    while xs[0] == "cons":
        yield xs[1]
        xs = xs[2]
    if xs != ["nil"]:
        raise ValueError("unknown list")

def pairs(ps):
    out = "no_pairs"
    for p in reversed(list(ps)):
        out = f"(next_pair {p} {out})"
    return out

def operand(a):
    if a[0] == "constant":
        return "(same_constant refl)"
    if a[0] == "copy":
        return "(same_copy refl)"
    raise ValueError(a)

def operands(xs):
    return pairs(map(operand, elements(xs)))

def place(p):
    if p[0] == "deref":
        return f"(same_deref {operand(p[1])} refl)"
    if p[0] == "unaligned":
        return f"(same_unaligned {place(p[1])})"
    if p[0] == "field_of":
        return f"(same_field {place(p[1])})"
    raise ValueError(p)

def expr(e):
    if e[0] in ("operand","extract"):
        return f"(same_{e[0]} {operand(e[1])})"
    if e[0] in ("cast","truncating_cast"):
        return f"(same_{e[0]} refl refl {operand(e[3])})"
    if e[0] == "is_same" and e[1][0] == e[2][0] == "from_table":
        return f"(same_is_same (same_table {operand(e[1][1])}) (same_table {operand(e[2][1])}))"
    if e[0] == "binary":
        return f"(same_binary refl {operand(e[3])} {operand(e[4])})"
    if e[0] == "unary":
        return f"(same_unary refl {operand(e[3])})"
    if e[0] == "construct":
        return f"(same_construct refl {operands(e[3])})"
    if e[0] == "static_pointer":
        return "same_static_pointer"
    if e[0] == "intrinsic":
        typed = ("atomic_store","atomic_load","wide","repeat","swap","compare_exchange")
        name = f"(same_{e[1][0]} refl)" if e[1][0] in typed else "(untyped refl)"
        if e[1][0] == "transmute":
            name = "(same_transmute refl refl)"
        return f"(same_intrinsic {name} {operands(e[2])})"
    if e[0] in ["load","address_of","variant_at"]:
        return f"(same_{e[0]} {place(e[1])})"
    raise ValueError(e)

def arms(a):
    if a[0] == "arm":
        return f"(copy_arm {body(a[2])} {arms(a[3])})"
    if a[0] == "otherwise":
        return f"(copy_otherwise {body(a[1])})"
    raise ValueError(a)


def statement(s):
    if s[0] == "abort":
        return "copy_abort"
    if s[0] == "switch":
        return f"(copy_switch {operand(s[1])} {arms(s[2])})"
    if s[0] == "unreachable":
        return "copy_unreachable"
    if s[0] == "exit":
        return "(copy_exit grind)"
    if s[0] == "block":
        return f"(copy_block {body(s[1])})"
    if s[0] == "assign":
        return f"(copy_assign refl {expr(s[2])})"
    if s[0] == "store":
        return f"(copy_store {place(s[1])} {operand(s[2])})"
    if s[0] == "call" and s[2][0] == "function" and s[2][2] == ["nil"]:
        return f"(copy_call refl (same_function no_pairs) {operands(s[3])})"
    if s[0] == "bulk":
        return f"(copy_bulk refl {operands(s[3])})"
    if s[0] == "cond":
        return f"(copy_cond {operand(s[1])} {body(s[2])} {body(s[3])})"
    if s[0] == "return":
        return f"(copy_return refl {operand(s[1])})"
    raise ValueError(s)

def body(b):
    if b[0] == 'skip':
        return "copy_nothing"
    if b[0] == 'seq':
        return f"(copy_next (refl, refl) {statement(b[1])}\n        {body(b[2])})"
    raise ValueError(b)

def items(path):
    return {int(i):(m,n) for i,m,n in re.findall(r'0 = (\d+); 1 = Mir(\d+)\.item(\d+)\}',path.read_text())}

def raw_body(v):
    return v.split("; body = ",1)[1]

def shape(v):
    return re.sub(r'\b(copy|assign|call|bulk|generic)" \d+', r'\1" #', raw_body(v))

def uses(v):
    return map(int,re.findall(r'\b(?:copy|assign|call|bulk)" (\d+)',raw_body(v)))

def listing(mapping):
    if not mapping:
        return "[]"
    return "[ " + ", ".join(f"some {mapping[x]}" if x in mapping else "none"
                           for x in range(max(mapping,default=-1)+1)) + " ]"

def product(checks):
    return "".join(f"({p}, " for p in checks)+"tt"+")"*len(checks)

def issue(s,t,old,new,out,special=False):
    proofs = []
    imports = set()
    for k,v in t.items():
        if k not in s or shape(s[k]) != shape(v):
            continue
        parts = re.fullmatch(r'record \{generics = (.*?); parameters = (.*?); result = (.*?); variables = (.*?); body = (.*?); \}',
                          re.sub(r'"Rattle(Language.Syntax|Generated.Terms).([a-zA-Z0-9_\-]+)"',r'\2',v))
        before,a = old[k]
        after,b = new[k]
        imports.add(f"from ZipGraceOptimizer.Mir{before} use item{a} as old_{b}")
        imports.add(f"from ZipGraceCompleteMir.Mir{after} use item{b} as new_{b}")
        parameters = list(elements(parse(parts[2])))
        renaming = [(x,x) for x in range(len(parameters))] + list(zip(uses(s[k]),uses(v)))
        forward = dict(renaming)
        backward = {y:x for x,y in renaming}
        if len(set(renaming)) != len(forward) or len(forward) != len(backward):
            raise ValueError(f"ambiguous local numbering at {k}")
        types = product(["(refl, refl)" if x in forward else "tt" for x in range(max(forward,default=-1)+1)])
        kind, lemma, rule = "Checked", "replacement", "certify_copy"
        args = ""
        if special:
            kind, lemma, rule = "Specialized", "specialization", "certify_instance"
            args = f" (source_callee {k}).generic_args"
        proofs.append((k, f"""
pub row_{b} : {kind} {k}
row_{b} =
    {lemma} {k} old_{b} new_{b} refl refl λ instances.
      {rule} old_{b} new_{b}{args} instances
        {listing(forward)} {listing(backward)}
        (record {{ has_terms = refl; has_layouts = refl }})
        (record {{ has_terms = refl; has_layouts = refl }})
        {product(["refl"]*len(parameters))} {pairs('refl' for _ in parameters)} refl {types}
        {body(parse(parts[5]))}
"""))
    header = """-- SPDX-License-Identifier: Apache-2.0
-- Generated from the verified source and optimizer listings.
from RattleMirOptimizer.Copying use copy_next, copy_nothing, copy_return, copy_store, copy_bulk, copy_assign, copy_cond, copy_call, copy_block, copy_exit
from RattleMirOptimizer.Matching use no_pairs, next_pair, same_binary, same_unary, same_intrinsic, same_atomic_store,
    same_operand, same_extract, same_cast, same_truncating_cast, same_is_same, same_table, same_atomic_load, same_wide, same_repeat,
    untyped, same_load, same_construct, same_address_of, same_deref, same_field, same_function
from RattleMirOptimizer.Renaming use same_constant, same_copy
from ZipGraceOptimizer.CopyRows use Checked, replacement, certify_copy, Certified
from Prim.Native.Nat use ℕ
from std.List use List, [], ◌∷◌
from std.Option use some
from std.Path use refl
"""
    cert = "Certified"
    if special:
        cert = "Specializations"
        header = """-- SPDX-License-Identifier: Apache-2.0
-- Generated from the two listings and the producer's instance descriptors.
from RattleMirOptimizer.Copying use copy_next, copy_nothing, copy_return, copy_assign, copy_switch,
    copy_arm, copy_otherwise, copy_unreachable
from RattleMirOptimizer.Matching use no_pairs, next_pair, same_operand, same_extract,
    same_construct, same_deref, same_variant_at
from RattleMirOptimizer.Renaming use same_constant, same_copy
from ZipGraceOptimizer.CopyRows use certify_instance
from ZipGraceOptimizer.Origins use source_callee, Specialized, specialization, Specializations
from Prim.Native.Nat use ℕ
from std.List use List, [], ◌∷◌
from std.Option use some
from std.Path use refl
"""
    if any(" none" in p for _,p in proofs):
        header = header.replace("from std.Option use some", "from std.Option use none, some")
    text = header+"\n".join(sorted(imports))+"\n"+"".join(p for _,p in proofs)
    text += "\nabbrev pub issued : List ℕ\nissued = [ " + ", ".join(str(k) for k,_ in proofs) + " ]\n"
    text += "\npub certificate : " + cert + " issued\ncertificate = " + "".join(
        f"(row_{new[k][1]}, " for k,_ in proofs) + "tt" + ")"*len(proofs) + "\n"
    out.write_text(text)
    return proofs

def quote_origins(root,src):
    from prepare import HERE, tables, verified
    import os
    import subprocess
    import tempfile

    terms = verified(HERE / "origins.terms.gz",
                     "8ac285f49cf8531148d1b41b78feec84df82c1714458ddb954777ebfa7526d5e")
    (descriptions, declarations), = tables(terms)
    if declarations:
        raise ValueError("unexpected declarations in the instance descriptors")
    with tempfile.TemporaryDirectory() as temp:
        q = Path(temp)/"src"
        q.mkdir()
        (q/"Lib.antt").touch()
        quote = root / "rattle/bootstrap/recheck/quote.awk"
        subprocess.run(["awk", "-v", "crates=Quoted-0.code", "-v", "terms=RattleGenerated.Terms",
                        "-f", str(quote)], cwd=temp, input=terms, check=True, env=dict(os.environ, LC_ALL="C"))
        if [f.name for f in q.glob("Mir*.antt")] != ["Mir1.antt"]:
            raise ValueError("unexpected instance module count")
        for filename in ("Mir1.antt", "Crates.antt"):
            module = (q/filename).read_text().replace("Build.", "ZipGraceOptimizer.").replace("Mir1", "OriginMir1")
            (src/("Origin"+filename)).write_text(module)
    # This only proposes the source function to instantiate. The kernel
    # obtains the callee ID and generic arguments from the descriptor's call.
    return {k:int(re.search(r'\.function" (\d+)', v)[1]) for k,v in descriptions.items()}


def run(root):
    from prepare import HERE, tables
    (s, _), = tables(gzip.decompress((HERE/"source.terms.gz").read_bytes()))
    (t, _), _ = tables(gzip.decompress((HERE.parent/"complete-mir/complete.terms.gz").read_bytes()))
    base = root/"rattle/tools/arm64-asm/proofs"
    src = base/"zip-optimizer-check/src"
    old = items(src/"Crates.antt")
    new = items(base/"zip-complete-mir-check/src/Crates.antt")
    proofs = issue(s,t,old,new,src/"Issued.antt")
    if len(proofs) != 78:
        raise ValueError(f"wrong copy certificate count: {len(proofs)}")
    origins = quote_origins(root,src)
    if origins.keys() != t.keys()-s.keys() or not set(origins.values()) <= s.keys():
        raise ValueError("instance descriptors differ from fresh IDs or refer outside source")
    specialized = issue({k:s[before] for k,before in origins.items()},t,
                        {k:old[before] for k,before in origins.items()},new,src/"SpecializedRows.antt",special=True)
    if len(specialized) != 15:
        raise ValueError(f"wrong specialization count: {len(specialized)}")
    remaining = len(t) - len(proofs) - len(specialized)
    print(f"Generated {len(proofs)} replacements and {len(specialized)} specializations from "
          f"{len(origins)} descriptors, {remaining} row obligations remain.")


if __name__ == "__main__":
    run(Path(sys.argv[1]).resolve())
