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
assert mode in ('1','2')
key=0xa0335f2393448e51
original=p[key]
result=q[key]
source=parts(original[2])
params=list(elements(parse(source[1])))
if mode=='1':
    owned=list(elements(parse(source[3])))
    kinds={0:0}
    slots=[convert(x,0,kinds) for x in owned]
    cut={0xdf5b3a8c2aeb8bb2:{0:2,1:0,3:1},0x13058fc5e86fc13b:{1:0},
         0xa7809a13140f2207:{0:4,1:3},0xd7350cb77977ccfe:{}}
    expanded=convert(source[-1],0,kinds)
else:
    prior=json.loads(Path('inline-1.json').read_text())
    owned=prior['slots']
    slots=owned[:]
    cut={0x133c588b43547f8a:{},0x523b6e54c080b98e:{0:3,1:0},0x6faec247b155ca41:{0:3,1:0}}
    expanded=prior['body']
root_length=len(params)+len(owned)
defs=[]
def nested_copies(t,delta,kinds,dst,depth=0):
    if t==['skip']:
        return 'copy_nothing',t
    st,tail=t[1:]
    if st[0]=='return':
        assert tail==['skip']
        a=st[1]
        ret=['assign',dst,['operand',convert(a,delta,kinds)]]
        return f'(inline_return refl {operand(a)})',seq([ret,['exit',[str(depth)]]])
    step,_=ordinary_step(st,lambda child: nested_copies(child,delta,kinds,dst,depth+int(st[0] in ('block','loop'))))
    if st[0]=='cond':
        updated=['cond',convert(st[1],delta,kinds),*(nested_copies(b,delta,kinds,dst,depth)[1] for b in st[2:])]
    elif st[0] in ('block','loop'):
        updated=[st[0],nested_copies(st[1],delta,kinds,dst,depth+1)[1]]
    else:
        updated=convert(st,delta,kinds)
    more,after=nested_copies(tail,delta,kinds,dst,depth)
    return f'(copy_next (refl, refl) {step} {more})',['seq',updated,after]

def is_early(t):
    if t[0]=='return':return True
    return any(is_early(a) for a in t[1:])
def walk(t):
    if t==['skip']:return 'copy_nothing',t
    op,tail=t[1:]
    if op[0]=='call' and op[2][0]=='function' and (callee:=int(op[2][1][0])) in cut:
        assert op[2][2]==['nil']
        helper=p[callee]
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
        before_return=seq(body[:-1])
        early=is_early(before_return)
        copy_proof,nudged=nested_copies(before_return,first,cut[callee],op[1])
        last=['assign',op[1],['operand',convert(body[-1][1],first,cut[callee])]]
        defs.append((name,callee,module,hid,first,len(variables),early))
        next_proof,next_body=walk(tail)
        placement=f'(placed_at_offset h {name} (environment {name}) {first} {product(["refl"]*len(variables))})'
        if early:
            placement=f'(let placed = {placement} in record {{ in_range = placed.in_range; apart = placed.apart; typed = placed.typed }})'
        proof=f"""(inline_body
            {{start = prefix {len(body)-1} {name}.body}} {{ending = suffix {len(body)-1} {name}.body}}
            {{body = {render(nudged)}}} {{last = {render(seq([last]))}}}
            {{new = {render(next_body)}}}
            offer_{index} refl {operands(op[3])}
            {placement}
            refl {copy_proof}
            (last_return skip {operand(body[-1][1])})
            {next_proof})"""
        passing=[['assign',[str(first+i)],['operand',a]] for i,a in enumerate(args)]
        inside=seq([*flatten_bodies(nudged),last])
        chunks=[['block',inside]] if early else flatten_bodies(inside)
        return proof,seq([*passing,*chunks,*flatten_bodies(next_body)])
    step,st=ordinary_step(op,walk)
    advance,after=walk(tail)
    return f'(copy_next (refl, refl) {step}\n        {advance})',['seq',st,after]

def main():
    proof,middle=walk(expanded)
    origin_import=(f'from ZipGraceOptimizer.Mir{original[0]} use item{original[1]} as original' if mode=='1' else
                   'from ZipRelease.Inline1 use expanded as original, inlined as before_this')
    bindings=[origin_import,
              f'from ZipGraceCompleteMir.Mir{result[0]} use item{result[1]} as result']
    for tag,helper_key,m,i,f,nv,early in defs:
        bindings.append(f'from ZipGraceOptimizer.Mir{m} use item{i} as {tag}')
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
    for index,(tag,i,m,n,first,nv,early) in enumerate(defs):
        out+=f'''
abbrev pub offer_{index} : Inlining h g (function {i} [])
offer_{index} = record {{
    callee = plain_callee {i}; f = {tag}; terms = environment {tag};
    first = {first}; has_block = {'true' if early else 'false'};
    is_named = refl; is_defined = refl; starts = {start};
    is_later = (grind, λ x y _ found.
        under_bound {first} forward {product(['grind']*root_length)} x y found);
}}
'''
    base=(f'(as_written {hex(key)} original (environment original) refl {start})'
          if mode=='1' else 'before_this')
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
    Path(f'src/Inline{mode}.antt').write_text(out)
    Path(f'inline-{mode}.json').write_text(json.dumps({'body':middle,'slots':slots})+'\n')
    if mode=='2':
        Path('expanded.json').write_text(json.dumps(middle)+'\n')
    print([(hex(i),first,n) for _,i,_,_,first,n,_ in defs])
if __name__=='__main__':main()
