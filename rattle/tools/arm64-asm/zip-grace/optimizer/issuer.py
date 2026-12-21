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
    if e[0] == "intrinsic":
        typed = ("atomic_store","atomic_load","wide","repeat")
        name = f"(same_{e[1][0]} refl)" if e[1][0] in typed else "(untyped refl)"
        return f"(same_intrinsic {name} {operands(e[2])})"
    if e[0] in ["load","address_of"]:
        return f"(same_{e[0]} {place(e[1])})"
    raise ValueError(e)

def statement(s):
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
    return "[ " + ", ".join(f"some {mapping[x]}" if x in mapping else "none"
                           for x in range(max(mapping,default=-1)+1)) + " ]"

def product(checks):
    return "".join(f"({p}, " for p in checks)+"tt"+")"*len(checks)

def issue(s,t,old,new,out):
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
        proofs.append((k, f"""
pub row_{b} : Checked {k}
row_{b} =
    replacement {k} old_{b} new_{b} refl refl λ instances.
      certify_copy old_{b} new_{b} instances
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
    if any(" none" in p for _,p in proofs):
        header = header.replace("from std.Option use some", "from std.Option use none, some")
    text = header+"\n".join(sorted(imports))+"\n"+"".join(p for _,p in proofs)
    text += "\nabbrev pub issued : List ℕ\nissued = [ " + ", ".join(str(k) for k,_ in proofs) + " ]\n"
    text += "\npub certificate : Certified issued\ncertificate = " + "".join(
        f"(row_{new[k][1]}, " for k,_ in proofs) + "tt" + ")"*len(proofs) + "\n"
    out.write_text(text)
    return proofs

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
    print(f"Generated {len(proofs)} copy proofs, {len(t)-len(proofs)} row obligations remain.")


if __name__ == "__main__":
    run(Path(sys.argv[1]).resolve())
