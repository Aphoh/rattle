#!/usr/bin/env python3
import json
from pathlib import Path
from inline_recent import render,seq,flatten_bodies,issuer,ordinary_step
def copy(i):return ['copy',[str(i)]]
def mentions(tree,x):
    return tree==copy(x) or any(mentions(t,x) for t in tree[1:])
def at(i):return f'(record {{ position = {i}; found = refl }})'
def fact_name(kind,item):return f'({kind} {render(item)})'
def eq(a,facts):
    if a[0]=='copy':
        x=int(a[1][0])
        for i,(loc,kind,value) in enumerate(facts):
            if loc==x and kind=='equals':
                return value,f'(by_fact {x} {render(value)} grind {at(i)})'
    return a,f'(by_itself {render(a)} refl)'
def each(args,fs):
    out=['nil'];proof='both_empty'
    for a in reversed(list(issuer.elements(args))):
        b,step=eq(a,fs)
        out=['cons',b,out];proof=f'(both_next {step} {proof})'
    return out,proof
def subset_proof(old,new):
    proof='implies_nil'
    for it in reversed(new):
        x,k,v=it
        proof=f'(implies_cons {x} {fact_name(k,v)} {at(old.index(it))} {proof})'
    return proof
def assigned(x,old,new=None):
    kept=[it for it in old if it[0]!=x and not mentions(it[2],x)]
    term='clear_facts'
    for it in reversed(kept):
        y,k,v=it
        term=f'(add_fact {y} {fact_name(k,v)} (refl, inl (λ equal. omega only equal, {at(old.index(it))})) {term})'
    if new:
        k,v=new
        inform={'equals':'yields_equal','points_to':'yields_pointer'}[k]
        term=f'(add_fact {x} {fact_name(k,v)} (refl, inr (refl, {inform} {render(v)})) {term})'
        kept=[(x,k,v),*kept]
    return kept,term
def place(t,fs):
    op,*args=t
    if op=='deref':
        a,ty=args
        b,p=eq(a,fs)
        interm=[op,b,ty]
        ref=f'(in_deref {render(ty)} {p})'
        for i,(x,k,q) in enumerate(fs):
            if k=='points_to' and b==copy(x):
                eq_type='(record { is_aligned = refl; has_type = λ _ found. found })'
                made=f'(from_address {x} {render(ty)} {render(q)} {at(i)} {eq_type})'
                return interm,q,ref,made
        return interm,interm,ref,f'(from_pointer {render(b)} {render(ty)})'
    if op=='field_of':
        p,v,i=args
        j,q,ref,made=place(p,fs)
        fields=f'{render(v)} {render(i)}'
        return [op,j,v,i],[op,q,v,i],f'(in_field {fields} {ref})',f'(then_field {fields} {made})'
    if op=='element_of':
        p,i=args
        j,q,ref,made=place(p,fs)
        index,k=eq(i,fs)
        return [op,j,index],[op,q,index],f'(in_element {ref} {k})',f'(then_element {render(index)} {made})'
    raise ValueError(t)
def rvalue(t,fs):
    op,*args=t
    if op=='operand':
        a,p=eq(args[0],fs)
        y=[op,a]
        return y,f'(in_operand {p})',f'(stays {render(y)})',('equals',a)
    if op=='address_of' and args[0][0]=='deref':
        source,ty=args[0][1:]
        a,checked=eq(source,fs)
        old=['address_of',['deref',a,ty]]
        y=['operand',a]
        return y,f'(in_address_of (in_deref {render(ty)} {checked}))',f'(folded {render(old)} {render(a)} (deref_address {render(a)} {render(ty)}))',('equals',a)
    if op in ('load','address_of'):
        z,y,p,f=place(args[0],fs)
        t=[op,y]
        comp='composed_load' if op=='load' else 'composed_address'
        shape=f'(stays {render(t)})' if z==y else f'({comp} {f})'
        return t,f'(in_{op} {p})',shape,('points_to',y) if op=='address_of' else None
    if op=='binary':
        tag,ty,a,b=args
        x,r=eq(a,fs); y,s=eq(b,fs)
        z=[op,tag,ty,x,y]
        return z,f'(in_binary {render(tag)} {render(ty)} {r} {s})',f'(stays {render(z)})',None
    if op=='static_pointer':
        return t,f'(in_static_pointer {render(args[0])})',f'(stays {render(t)})',None
    if op=='intrinsic':
        tag,ops=args
        vals,p=each(ops,fs)
        z=[op,tag,vals]
        return z,f'(in_intrinsic {render(tag)} {p})',f'(stays {render(z)})',None
    raise ValueError(t)
def writes(t):
    if t==['skip']:
        return set()
    s,tail=t[1:]
    op,*args=s
    here=set()
    if op in ('assign','call'):
        here.add(int(args[0][0]))
    elif op in ('block','loop'):
        here=writes(args[0])
    elif op=='cond':
        here=writes(args[1]) | writes(args[2])
    return here | writes(tail)

def propagate(t,fs,exits=()):
    if t==['skip']:return t,'nothing_left',fs
    s,tail=t[1:]
    op,*args=s
    match op:
        case 'assign':
            x=int(args[0][0])
            value,r,simp,learn=rvalue(args[1],fs)
            after,meaning=assigned(x,fs,learn)
            step=f'(of_assign {x} {r} {simp} {meaning})'
            hit=[op,args[0],value]
        case 'store':
            _,place_,before,composed=place(args[0],fs)
            v,operand=eq(args[1],fs)
            step=f'(of_store {before} {composed} {operand})'
            hit=[op,place_,v]
            after=fs
        case 'call':
            x=int(args[0][0])
            id,g=args[1][1:]
            assert g==['nil']
            operands,checked=each(args[2],fs)
            after,keep=assigned(x,fs)
            step=f'(of_definition {x} (in_call (in_function {render(id)} both_empty) {checked}) {keep})'
            hit=[op,args[0],args[1],operands]
        case 'cond':
            val,check=eq(args[0],fs)
            yes,first,y=propagate(args[1],fs,exits)
            no,second,n=propagate(args[2],fs,exits)
            after=n if y is None else y if n is None else [x for x in y if x in n]
            def narrow(term,facts):
                if facts==after:return term
                ent='tt' if facts is None else subset_proof(facts,after)
                return f'(forgetting implies_self {term} {ent})'
            step=f'(of_cond {check} (without_key {render(val)}) (without_key {render(val)}) {narrow(first,y)} {narrow(second,n)} written_cond)'
            hit=[op,val,yes,no]
        case 'block' | 'loop':
            old=args[0]
            changes=writes(old)
            stable=[fact for fact in fs if fact[0] not in changes
                    and not any(mentions(fact[2],x) for x in changes)]
            inv='[ '+', '.join(f'({x}, {fact_name(k,v)})' for x,k,v in stable)+' ]' if stable else '[]'
            body,proof,end=propagate(old,stable,(stable,*exits))
            reduced=f'(forgetting {{more = {"none" if end is None else "some _"}}} implies_self {proof} {subset_proof(end,stable) if end is not None else "tt"})'
            if op=='loop':
                assert end is not None
                step=f'(forgetting {subset_proof(fs,stable)} (of_loop {reduced}) tt)'
                after=None
            else:
                step=f'(forgetting {subset_proof(fs,stable)} (of_block {{after = some {inv}}} {reduced}) implies_self)'
                after=stable
            hit=[op,body]
        case 'exit':
            assert tail==['skip']
            depth=int(args[0][0])
            inv=exits[depth]
            term='[ '+', '.join(f'({x}, {fact_name(k,v)})' for x,k,v in inv)+' ]'
            if not inv:term='[]'
            return t,f'(exit_with {depth} {term} refl {subset_proof(fs,inv)})',None
        case 'return':
            assert tail==['skip']
            v,step=eq(args[0],fs)
            return seq([[op,v]]),f'(of_return {step})',None
        case _:
            raise ValueError(s)
    if after is None:
        assert tail==['skip']
        return seq([hit]),step,None
    next_ast,next_step,final=propagate(tail,after,exits)
    return ['seq',hit,next_ast],f'(in_turn {step}\n      {next_step})',final

if __name__=='__main__':
    start=json.loads(Path('expanded.json').read_text())
    draft,proof,end=propagate(start,[])
    assert end is None
    Path('propagated.json').write_text(json.dumps(draft)+'\n')
    hdr=Path('generator/Propagate.header').read_text()
    code=hdr+f'''
abbrev pub propagated_body : M.Body
propagated_body = {render(draft)}

abbrev pub propagated : M.Function
propagated = with_body expanded [] propagated_body

pub address_pass : IsPropagation context expanded [] propagated_body
address_pass = record {{ has_layouts = refl; ending = none; of_body = {proof} }}

pub inlined_and_propagated : Derived compacted picked (plain_callee 0x46e00326a372a08c) propagated
inlined_and_propagated =
    after_pass (environment expanded) inlined
      (record {{ has_terms = refl; has_layouts = refl }})
      (by_propagating [] propagated_body address_pass)
'''
    Path('src/Address.antt').write_text(code)
