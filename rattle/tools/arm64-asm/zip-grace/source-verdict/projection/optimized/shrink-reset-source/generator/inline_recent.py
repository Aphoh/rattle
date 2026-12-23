#!/usr/bin/env python3
from pathlib import Path
import json
import sys
from scan import p,q,parts,parse,elements,flatten_bodies
import issuer
from issuer import operand, operands, listing, product, pairs
def seq(xs):
    out=['skip']
    for x in reversed(xs):out=['seq',x,out]
    return out
def render(tree):
    name,*args=tree
    if name.isdecimal():return name
    if name=='nil':return '[]'
    if name=='cons':return '[ '+', '.join(map(render,elements(tree)))+' ]'
    return 'M.'+name if not args else '(M.'+name+' '+' '.join(map(render,args))+')'
def convert(tree,delta,kinds):
    op,*a=tree
    if op in ('assign','call','copy'):
        return [op,[str(int(a[0][0])+delta)],*(convert(t,delta,kinds) for t in a[1:])]
    if op=='generic':return [op,[str(kinds[int(a[0][0])])]]
    return [op,*(convert(t,delta,kinds) for t in a)]
ip=issuer.place
def matching_place(t):
    if t[0]=='element_of':return f'(same_element {matching_place(t[1])} {operand(t[2])})'
    return ip(t)
issuer.place=matching_place
def ordinary_step(t,run_child):
    op,*x=t
    if op in ('block','loop'):
        proof,updated=run_child(x[0]);return f'(copy_{op} {proof})',[op,updated]
    if op=='cond':
        yes,a=run_child(x[1]);no,b=run_child(x[2])
        return f'(copy_cond {operand(x[0])} {yes} {no})',[op,x[0],a,b]
    return issuer.statement(t),t
def preserve(t):
    if t==['skip']:return 'copy_nothing',t
    assert t[0]=='seq'
    s,tail=t[1:]
    proof,_=ordinary_step(s,preserve)
    return f'(copy_next (refl, refl) {proof} {preserve(tail)[0]})',t
mode = sys.argv[1] if __name__=='__main__' else '1'
key=0xcbf8c1f96859ff98 if mode=='reset' else 0xff05195265777c72
original=p[key]
result=q[key]
source=parts(original[2])
params=list(elements(parse(source[1])))
if mode in ('1','reset'):
    owned=list(elements(parse(source[3])))
    kinds={0:0}
    slots=[convert(x,0,kinds) for x in owned]
    cut=({0xff05195265777c72:{0:0,1:1,2:2,3:3}} if mode=='reset' else
         {0x7441d5b1732a6845:{0:1},0x50e3ec98995aded8:{0:3}})
    expanded=convert(source[-1],0,kinds)
else:
    prior=json.loads(Path('inline-1.json').read_text())
    owned=prior['slots']
    slots=owned[:]
    cut={0xf27b0aacd8d48f98:{0:2},0xb985d88e9b5f36dd:{}}
    expanded=prior['body']
root_length=len(params)+len(owned)
defs=[]
def walk(t):
    if t==['skip']:return 'copy_nothing',t
    op,tail=t[1:]
    if op[0]=='call' and op[2][0]=='function' and (callee:=int(op[2][1][0])) in cut:
        assert op[2][2]==['nil']
        helper=(q if mode=='reset' else p)[callee]
        x=parts(helper[2])
        ps=list(elements(parse(x[1])))
        arguments=list(elements(op[3]))
        assert len(ps)==len(arguments)
        body=flatten_bodies(x[-1])
        assert body[-1][0]=='return'
        first=len(params)+len(slots)
        index=len(defs)
        name=f'callee_{index}'
        module,hid,_=helper
        args=arguments
        variables=ps+list(elements(parse(x[3])))
        slots.extend(convert(v,first,cut[callee]) for v in variables)
        nudged=convert(seq(body[:-1]),first,cut[callee])
        last=['assign',op[1],['operand',convert(body[-1][1],first,cut[callee])]]
        defs.append((name,callee,module,hid,first,len(variables)))
        next_proof,next_body=walk(tail)
        proof=f"""(inline_body
            {{start = prefix {len(body)-1} {name}.body}} {{ending = suffix {len(body)-1} {name}.body}}
            {{body = {render(nudged)}}} {{last = {render(seq([last]))}}}
            {{new = {render(next_body)}}}
            offer_{index} refl {operands(op[3])}
            (placed_at_offset h {name} (environment {name}) {first} {product(['refl']*len(variables))})
            refl {preserve(seq(body[:-1]))[0]}
            (last_return skip {operand(body[-1][1])})
            {next_proof})"""
        passing=[['assign',[str(first+i)],['operand',a]] for i,a in enumerate(args)]
        return proof,seq([*passing,*flatten_bodies(nudged),last,*flatten_bodies(next_body)])
    step,st=ordinary_step(op,walk)
    advance,after=walk(tail)
    return f'(copy_next (refl, refl) {step}\n        {advance})',['seq',st,after]

def main():
    proof,middle=walk(expanded)
    origin_import=(f'from ZipGraceOptimizer.Mir{original[0]} use item{original[1]} as original' if mode in ('1','reset') else
                   'from ZipShrink.Inline1 use expanded as original, inlined as before_this')
    bindings=[origin_import,
              f'from ZipGraceCompleteMir.Mir{result[0]} use item{result[1]} as result']
    for tag,helper_key,m,i,f,nv in defs:
        lib='ZipGraceCompleteMir' if mode=='reset' else 'ZipGraceOptimizer'
        bindings.append(f'from {lib}.Mir{m} use item{i} as {tag}')
    forward=listing(dict(enumerate(range(root_length))))
    start='(record { has_terms = refl; has_layouts = refl })'
    header=Path('generator/Inline.header').read_text()
    out='\n'.join(bindings)+'\n'+header+f'''
abbrev pub expanded : Function
expanded = record result {{
    variables = [ {', '.join(map(render,slots))} ];
    body = {render(middle)};
}}

abbrev pub offers : Program
offers = offering compacted (λ _. none) compacted.functions

abbrev pub forward : Numbering
forward = {forward}

abbrev pub h : Host
h = host_of offers picked expanded (environment expanded)

abbrev pub g : Guest
g = guest_of original (environment original) (number forward) (λ _. false) 0 to_caller
'''
    for index,(tag,i,m,n,first,nv) in enumerate(defs):
        out+=f'''
abbrev pub offer_{index} : Inlining h g (function {i} [])
offer_{index} = record {{
    callee = plain_callee {i}; f = {tag}; terms = environment {tag};
    first = {first}; has_block = false;
    is_named = refl; is_defined = refl; starts = {start};
    is_later = (grind, λ x y _ found.
        under_bound {first} forward {product(['grind']*root_length)} x y found);
}}
'''
    base=(f'(as_written {hex(key)} original (environment original) refl {start})'
          if mode in ('1','reset') else 'before_this')
    keep=product(['refl']*len(params))
    names=pairs(['refl']*len(params))
    out+=f'''
pub inline_check : CopiesAt offers picked original [] expanded []
inline_check =
    certify_again original expanded [] picked forward forward offers (λ _. false)
        {start} {start} {keep} {names} refl
        {product(['(refl, refl)']*root_length)}
        {proof}

pub inlined : Derived compacted picked (plain_callee {hex(key)}) expanded
inlined =
    after_copying (λ _. none) compacted.functions
        {base}
        (λ _ f absent. absurd (none-ne-some f absent))
        (λ id f found. as_shared id f found)
        inline_check
'''
    if mode=='reset':
        imports='''from ZipShrink.Finish use shrink_derived
from ZipGraceOptimizer.Rows use cases
from RattleMirOptimizer.Inlined use origin
from native.Bool use eqb, eqb-eq-true_iff
from std.Bool use cond
from std.Option use Option, some-injective
from std.Path use ◌≡◌
'''
        closed='''abbrev pub selected : ℕ → Option Function
selected id = cond (eqb id 0xff05195265777c72) (some callee_0) none

pub checked_offer : (id : ℕ) (f : Function) → selected id ≡ some f → Derived compacted picked (origin (picked id) id) f
checked_offer id f found =
    cases (eqb id 0xff05195265777c72)
      (λ yes.
        let id_eq = (eqb-eq-true_iff id 0xff05195265777c72).0 yes in
        let fun_eq = some-injective callee_0 f (rw yes at found) in
        rw (id_eq, ← fun_eq) shrink_derived)
      (λ no. absurd (none-ne-some f (rw no at found)))

'''
        out=imports+out.replace('abbrev pub offers : Program',closed+'abbrev pub offers : Program')
        out=out.replace('offering compacted (λ _. none) compacted.functions', 'offering compacted selected (λ _. none)')
        out=out.replace('after_copying (λ _. none) compacted.functions','after_copying selected (λ _. none)')
        out=out.replace('''(λ _ f absent. absurd (none-ne-some f absent))
        (λ id f found. as_shared id f found)''',
                        '''checked_offer
        (λ _ f absent. absurd (none-ne-some f absent))''')
    Path('src/ResetInline.antt' if mode=='reset' else f'src/Inline{mode}.antt').write_text(out)
    Path(f'inline-{mode}.json').write_text(json.dumps({'body':middle,'slots':slots})+'\n')
    if mode=='2':Path('expanded.json').write_text(json.dumps(middle)+'\n')
    if mode=='reset':Path('reset-expanded.json').write_text(json.dumps(middle)+'\n')
    print([(hex(i),first,n) for _,i,_,_,first,n in defs])
if __name__=='__main__':main()
