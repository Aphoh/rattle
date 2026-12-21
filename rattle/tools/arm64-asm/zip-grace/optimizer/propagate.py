#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Generate straight-line propagation certificates, then use the ordinary finishing rule."""
import gzip
import re
import sys
from pathlib import Path
from issuer import elements, parse, pairs, listing, product, items, statement


def term(tree):
    tag = tree[0]
    name = tag if tag.isdigit() or tag in ("cons","nil","string_of") else "M."+tag
    if len(tree) == 1:
        return name
    return "(" + " ".join([name]+[term(x) for x in tree[1:]])+")"


def listing_parts(row):
    short = re.sub(r'"Rattle(Language.Syntax|Generated.Terms).([a-zA-Z0-9_\-]+)"',r'\2',row)
    return re.fullmatch(r'record \{generics = (.*?); parameters = (.*?); result = (.*?); variables = (.*?); body = (.*?); \}',short)


def sequence(tree):
    stmts = []
    while tree[0] == 'seq':
        if tree[1][0] not in ('assign','store','call','bulk','abort','return'):
            return []
        stmts.append(tree[1])
        tree = tree[2]
    return stmts if tree == ['skip'] else []


def body(stmts):
    out = ['skip']
    for stmt in reversed(stmts):
        out = ['seq',stmt,out]
    return out


def reads(tree):
    if tree[0] == 'copy':
        yield tree[1][0]
    for child in tree[1:]:
        yield from reads(child)


def rename(tree, mapping):
    if tree[0] == 'generic':
        return ['generic']
    if tree[0] in ('copy','assign','call','bulk'):
        x = int(tree[1][0])
        return [tree[0],mapping.setdefault(x,len(mapping))]+[rename(v,mapping) for v in tree[2:]]
    return [tree[0]]+[rename(v,mapping) for v in tree[1:]]


def candidate(source, target):
    before,after = listing_parts(source),listing_parts(target)
    if max(before[5].count('(seq '),after[5].count('(seq ')) > 80:
        return
    old,new = sequence(parse(before[5])),sequence(parse(after[5]))
    if not old or not new:
        return
    env,seq = {},[]
    def transform(t):
        if t[0]=='copy' and t[1][0] in env:
            return env[t[1][0]]
        return [t[0]]+[transform(x) for x in t[1:]]
    changed = False
    for original in old:
        stmt = transform(original)
        changed |= original != stmt
        if stmt[0] in ('assign','call','bulk'):
            dest = stmt[1][0]
            env = {k:v for k,v in env.items() if k != dest and dest not in reads(v)}
            if stmt[0]=='assign' and stmt[2][0]=='operand' and dest not in reads(stmt[2][1]):
                env[dest]=stmt[2][1]
        seq.append(stmt)
        if stmt[0] in ('return','abort'):
            break
    if not changed:
        return
    live,drops = set(),set()
    for i in reversed(range(len(seq))):
        stmt = seq[i]
        if stmt[0]=='assign':
            dest = stmt[1][0]
            if dest not in live and stmt[2][0] in ('operand','static_pointer','address_of','extract'):
                drops.add(i)
                continue
            live.discard(dest)
        live.update(reads(stmt))
    filtered = [stmt for i,stmt in enumerate(seq) if i not in drops]
    count = len(list(elements(parse(before[2]))))
    lhs,rhs = [{x:x for x in range(count)} for _ in range(2)]
    if rename(body(filtered),lhs) != rename(body(new),rhs):
        return
    inverse = {v:k for k,v in rhs.items()}
    forward = {x:inverse[y] for x,y in lhs.items()}
    return old,seq,drops,count,forward


def each(xs):
    out = "both_empty"
    for proof in reversed(xs):
        out = f"(both_next {proof} {out})"
    return out


def known(i):
    return f"(record {{ position = {i}; found = refl }})"


def emit_steps(old,seq):
    steps = []
    facts = {}
    for i,stmt in enumerate(seq):
        src = old[i]
        def operand(a):
            if a[0]=='copy' and a[1][0] in facts:
                x=a[1][0]
                return f"(by_fact {x} {term(facts[x])} grind {known(list(facts).index(x))})"
            return f"(by_itself {term(a)} refl)"

        def operands(xs):
            return each([operand(x) for x in elements(xs)])

        def place(p):
            if p[0]=='deref':
                return f"(in_deref {term(p[2])} {operand(p[1])})"
            if p[0]=='field_of':
                return f"(in_field {term(p[2])} {term(p[3])} {place(p[1])})"
            if p[0]=='unaligned':
                return f"(in_unaligned {place(p[1])})"
            raise ValueError(p)

        def composed(p):
            if p[0]=='deref':
                return f"(from_pointer {term(p[1])} {term(p[2])})"
            if p[0]=='field_of':
                return f"(then_field {term(p[2])} {term(p[3])} {composed(p[1])})"
            if p[0]=='unaligned':
                return f"(then_unaligned {composed(p[1])})"
            raise ValueError(p)

        def value(e):
            op = e[0]
            if op=='operand':
                return f"(in_operand {operand(e[1])})"
            if op=='extract':
                return f"(in_extract {term(e[2])} {term(e[3])} {operand(e[1])})"
            if op in ('address_of','load'):
                return f"(in_{op} {place(e[1])})"
            if op=='binary':
                return f"(in_binary {term(e[1])} {term(e[2])} {operand(e[3])} {operand(e[4])})"
            if op=='static_pointer':
                return f"(in_static_pointer {term(e[1])})"
            if op=='construct':
                return f"(in_construct {term(e[1])} {term(e[2])} {operands(e[3])})"
            if op=='intrinsic':
                return f"(in_intrinsic {term(e[1])} {operands(e[2])})"
            raise ValueError(e)

        op = src[0]
        if op=='abort':
            tail = f"(cut_short {term(body(old[i+1:]))} (of_abort {term(src[1])}))"
            break
        if op=='return':
            tail = f"(of_return {operand(src[1])})"
            break
        if op=='store':
            steps.append(f"(of_store {place(src[1])} {composed(stmt[1])} {operand(src[2])})")
            continue
        x=src[1][0]
        following = [a for a in old[i+1:] for a in reads(a)]
        after = {y:a for y,a in facts.items() if x!=y and x not in reads(a) and y in following}
        if op=='assign' and stmt[2][0]=='operand' and x not in reads(stmt[2][1]) and x in following:
            after[x]=stmt[2][1]
        transition="clear_facts"
        for y,a in reversed(list(after.items())):
            report = (f"inr (refl, yields_equal {term(a)})" if x==y else
                      f"inl (grind, {known(list(facts).index(y))})")
            transition = f"(add_fact {y} (equals {term(a)}) (refl, {report}) {transition})"
        if op=='assign':
            step = f"(of_assign {x} {value(src[2])} (stays {term(stmt[2])}) {transition})"
        elif op=='call' and src[2][0]=='function' and src[2][2]==['nil']:
            step = f"(of_definition {x} (in_call (in_function {term(src[2][1])} both_empty) {operands(src[3])}) {transition})"
        elif op=='bulk':
            step = f"(of_definition {x} (in_bulk {term(src[2])} {operands(src[3])}) {transition})"
        else:
            raise ValueError(src)
        steps.append(step)
        facts=after
    return "\n        ".join([f"(step {s}" for s in steps]+[tail+")"*len(steps)])

HEADER="""-- SPDX-License-Identifier: Apache-2.0
-- Generated straight-line propagation certificates on the exact source and result tables.
from Prim.Native.Nat use ℕ
from ZipGraceOptimizer.CopyRows use Checked, Certified, certify_again
from ZipGraceOptimizer.Propagation use propagated, step, offered, middle, removed, clear_facts, add_fact
from RattleMirOptimizer.Copying use drop_assignment, copy_nothing, copy_next, copy_return, copy_abort,
    copy_call, copy_bulk, copy_assign, copy_store
from RattleMirOptimizer.Matching use next_pair, no_pairs, same_static_pointer, same_field, same_deref,
    same_address_of, same_load, same_function, same_binary, same_extract, same_construct, same_intrinsic,
    same_unaligned, same_swap, same_compare_exchange, same_atomic_store, same_transmute, untyped
from RattleMirOptimizer.Renaming use same_constant, same_copy
from RattleMirOptimizer.Propagate use of_assign, of_definition, of_store, of_return, cut_short, of_abort,
    by_itself, stays, equals, yields_equal, by_fact, from_pointer, then_field, then_unaligned
from RattleMirOptimizer.Operands use in_operand, in_extract, in_function, in_bulk, in_call, in_binary,
    in_deref, in_field, in_unaligned, in_address_of, in_load, in_static_pointer, in_construct, in_intrinsic,
    both_next, both_empty
from RattleGenerated.Terms use cons, nil, string_of
from std.Path use refl
from std.List use List, [], ◌∷◌
from std.Option use none, some
from std.Logic use inl, inr
use RattleLanguage.Syntax as M
"""


def issue(s,t,old,new,out):
    imports = set()
    proofs = []
    for k,v in t.items():
        if k not in s:
            continue
        plan = candidate(s[k],v)
        if plan is None:
            continue
        before,a = old[k]
        after,b = new[k]
        imports.add(f"from ZipGraceOptimizer.Mir{before} use item{a} as old_{b}")
        imports.add(f"from ZipGraceCompleteMir.Mir{after} use item{b} as new_{b}")
        source,seq,drops,count,forward=plan
        backward={y:x for x,y in forward.items()}
        types=product(["(refl, refl)" if x in forward else "tt" for x in range(max(forward,default=-1)+1)])
        copies="copy_nothing"
        for i in reversed(range(len(seq))):
            if i in drops:
                copies=f"(drop_assignment refl refl\n        {copies})"
            else:
                copies=f"(copy_next (refl, refl) {statement(seq[i])}\n        {copies})"
        proofs.append((k,f"""
abbrev mid_{b} : M.Body
mid_{b} = {term(body(seq))}

pub row_{b} : Checked {k}
row_{b} =
    propagated {k} old_{b} new_{b} mid_{b} refl refl
      (record {{ has_terms = refl; has_layouts = refl }})
      (record {{ has_layouts = refl; ending = none; of_body =
        {emit_steps(source,seq)};
      }}) λ instances.
        certify_again (middle old_{b} mid_{b}) new_{b} [] instances
          {listing(forward)} {listing(backward)} offered (removed {listing(forward)})
          (record {{ has_terms = refl; has_layouts = refl }})
          (record {{ has_terms = refl; has_layouts = refl }})
          {product(['refl']*count)} {pairs(['refl']*count)} refl {types}
          {copies}
"""))
    text=HEADER+"\n".join(sorted(imports))+"\n"+"".join(p for _,p in proofs)
    text+="\nabbrev pub issued : List ℕ\nissued = [ "+", ".join(str(k) for k,_ in proofs)+" ]\n"
    text+="\npub certificate : Certified issued\ncertificate = "+"".join(
        f"(row_{new[k][1]}, " for k,_ in proofs)+"tt"+")"*len(proofs)+"\n"
    out.write_text(text)
    return proofs


def run(root):
    from prepare import HERE,tables
    (s,_),=tables(gzip.decompress((HERE/"source.terms.gz").read_bytes()))
    (t,_),_=tables(gzip.decompress((HERE.parent/"complete-mir/complete.terms.gz").read_bytes()))
    base=root/"rattle/tools/arm64-asm/proofs"
    src=base/"zip-optimizer-check/src"
    old=items(src/"Crates.antt")
    new=items(base/"zip-complete-mir-check/src/Crates.antt")
    proofs=issue(s,t,old,new,src/"PropagatedRows.antt")
    if len(proofs)!=17:
        raise ValueError(f"wrong number of operand propagation proofs: {len(proofs)}")
    print(f"Generated {len(proofs)} operand propagation certificates.")


if __name__=="__main__":
    run(Path(sys.argv[1]).resolve())
