#!/usr/bin/env python3
"""Certify copy aliases and a one-field pointer projection in a loop."""
import sys
from pathlib import Path
from scan import p,q,parts,parse,elements,flatten_bodies
from issuer import listing,product,operand,statement as basic_statement,expr as basic_expr

def seq(stmts):
    out=['skip']
    for st in reversed(stmts):out=['seq',st,out]
    return out

def render(t):
    h,*a=t
    if h.isdecimal():return h
    if h=='nil':return '[]'
    if h=='cons':return '[ '+', '.join(map(render,elements(t)))+' ]'
    return 'M.'+h if not a else '(M.'+h+' '+' '.join(map(render,a))+')'

def copy(i):return ['copy',[str(i)]]
def mentions(tree,x):
    return tree==copy(x) or any(mentions(t,x) for t in tree[1:])

def witness_at(i):return f'(record {{ position = {i}; found = refl }})'
def atom(a,facts):
    if a[0]=='copy':
        x=int(a[1][0])
        for i,(loc,kind,replacement) in enumerate(facts):
            if loc==x and kind=='equals':
                return replacement,f'(by_fact {x} {render(replacement)} grind {witness_at(i)})'
    return a,f'(by_itself {render(a)} refl)'

def operands(a,facts):
    items=[]; proof='both_empty'
    for arg in reversed(list(elements(a))):
        replaced,evidence=atom(arg,facts)
        items.insert(0,replaced)
        proof=f'(both_next {evidence} {proof})'
    result=['nil']
    for it in reversed(items):result=['cons',it,result]
    return result,proof

def assigned(x,old,new=None,forget=False):
    kept=[] if forget else [r for r in old if r[0]!=x and not mentions(r[2],x)]
    out='clear_facts'
    for it in reversed(kept):
        y,kind,value=it
        formatted=f'({kind} {render(value)})'
        out=f'(add_fact {y} {formatted} (refl, inl (λ eq. omega only eq, {witness_at(old.index(it))})) {out})'
    if new is None:return kept,out
    kind,value=new
    evidence={'equals':'yields_equal','points_to':'yields_pointer'}[kind]
    term=render(value)
    return [(x,kind,value)]+kept,f'(add_fact {x} ({kind} {term}) (refl, inr (refl, {evidence} {term})) {out})'

def place(t,fs):
    h,*args=t
    if h=='deref':
        raw,ty=args
        a,rep=atom(raw,fs)
        updated=[h,a,ty]
        step=f'(in_deref {render(ty)} {rep})'
        for i,(x,kind,q) in enumerate(fs):
            if kind=='points_to' and a==copy(x):
                assert ty==['raw_pointer'] and q==['field_of',['deref',copy(9),['generic',['1']]],['0'],['0']]
                target=['field_of',q,['0'],['0']]
                proof=f'(first_field_of {{q = cell_place}} (M.copy {x}) M.raw_pointer (M.generic 3) cell_layout (from_address {x} (M.generic 3) cell_place {witness_at(i)} cell_place_layout))'
                return updated,target,step,proof
        return updated,updated,step,f'(from_pointer {render(a)} {render(ty)})'
    if h=='field_of':
        base,v,i=args
        adjusted,composed,step,shape=place(base,fs)
        fmt_args=' '.join(map(render,(v,i)))
        return [h,adjusted,v,i],[h,composed,v,i],f'(in_field {fmt_args} {step})',f'(then_field {fmt_args} {shape})'
    raise ValueError(t)

def expression(t,fs):
    h,*a=t
    if h=='operand':
        replacement,proof=atom(a[0],fs)
        final=[h,replacement]
        return final,f'(in_operand {proof})',f'(stays {render(final)})',('equals',replacement)
    if h in ('load','address_of'):
        interim,final,rep,comp=place(a[0],fs)
        t=[h,final]
        simpl=f'(stays {render(t)})' if final==interim else f'(composed_{h.split("_of")[0]} {comp})'
        fact=('points_to',final) if h=='address_of' else None
        return t,f'(in_{h} {rep})',simpl,fact
    if h=='thread_local_pointer':
        return t,f'(in_thread_local_pointer {render(a[0])})',f'(stays {render(t)})',None
    if h=='extract':
        value,rep=atom(a[0],fs)
        t=[h,value,*a[1:]]
        v,i=map(render,a[1:])
        return t,f'(in_extract {v} {i} {rep})',f'(stays {render(t)})',None
    if h=='binary':
        op,ty,x,y=a
        x,r=atom(x,fs);y,s=atom(y,fs)
        t=[h,op,ty,x,y]
        return t,f'(in_binary {render(op)} {render(ty)} {r} {s})',f'(stays {render(t)})',None
    if h=='intrinsic':
        args,proof=operands(a[1],fs)
        t=[h,a[0],args]
        return t,f'(in_intrinsic {render(a[0])} {proof})',f'(stays {render(t)})',None
    raise ValueError(t)

def propagate(stmts):
    facts=[]
    proposed=[];proof=[]
    for st in stmts:
        h,*a=st
        if h=='assign':
            x=int(a[0][0])
            final,rep,simpl,learn=expression(a[1],facts)
            facts,out=assigned(x,facts,learn)
            proposed.append([h,a[0],final])
            proof.append(f'(of_assign {x} {rep} {simpl} {out})')
        elif h=='store':
            _,final,rep,comp=place(a[0],facts)
            source,rs=atom(a[1],facts)
            proposed.append([h,final,source])
            proof.append(f'(of_store {rep} {comp} {rs})')
        elif h=='cond':
            b,rep=atom(a[0],facts)
            condition=render(b)
            hot=flatten_bodies(a[1])
            assert len(hot)==1 and a[2]==['skip']
            terminal=hot[0]
            if terminal[0]=='return':
                value,term=atom(terminal[1],facts)
                hot_proof=f'(of_return {term})'
                hot=[['return',value]]
            else:
                assert terminal==['exit',['0']]
                hot_proof='exit_empty'
            proposed.append([h,b,seq(hot),['skip']])
            proof.append(f'(of_cond {rep} (without_key {condition}) (without_key {condition}) (terminal_covers {hot_proof}) nothing_left written_cond)')
        elif h=='call':
            d,callee,args=a
            assert callee[0]=='indirect'
            assert st is stmts[-1]
            dst,rs=atom(callee[1],facts)
            passed,all_rs=operands(args,facts)
            facts,out=assigned(int(d[0]),facts,forget=True)
            proposed.append([h,d,['indirect',dst],passed])
            proof.append(f'(of_definition {d[0]} (in_call (in_indirect {rs}) {all_rs}) {out})')
        else:raise ValueError(st)
    assert not facts
    result='nothing_left'
    for step in reversed(proof):result=f'(in_turn {step}\n      {result})'
    return proposed,result

def expr(t):
    return 'same_thread_local_pointer' if t[0]=='thread_local_pointer' else basic_expr(t)

def compare(a,b,forward,dead):
    if a==b==['skip']:return 'copy_nothing'
    assert a[0]=='seq'
    s,left=a[1:]
    if s[0]=='assign' and int(s[1][0]) in dead:
        return '(drop_assignment refl refl '+compare(left,b,forward,dead)+')'
    assert b[0]=='seq'
    t,right=b[1:]
    assert s[0]==t[0]
    def fit(x,y):
        op,*xs=x; op2,*ys=y
        assert op==op2 and len(xs)==len(ys), (x,y)
        if op in ('copy','assign','call'):
            i,j=int(xs[0][0]),int(ys[0][0])
            assert forward.setdefault(i,j)==j
            xs=xs[1:];ys=ys[1:]
        if not xs and x!=y and op.isdecimal(): assert x==y
        if op=='generic':return # AnTT compares the resolved types
        for m,n in zip(xs,ys):fit(m,n)
    if s[0] in ('loop','block'):
        step=f'(copy_{s[0]} {compare(s[1],t[1],forward,dead)})'
    elif s[0]=='cond':
        fit(s[1],t[1])
        step=f'(copy_cond {operand(t[1])} {compare(s[2],t[2],forward,dead)} {compare(s[3],t[3],forward,dead)})'
    else:
        fit(s,t)
        if t[0]=='assign':step=f'(copy_assign refl {expr(t[2])})'
        elif t[0]=='call':
            assert t[2][0]=='indirect'
            args='no_pairs'
            for item in reversed(list(elements(t[3]))):args=f'(next_pair {operand(item)} {args})'
            step=f'(copy_call refl (same_indirect {operand(t[2][1])}) {args})'
        else:step=basic_statement(t)
    return '(copy_next (refl, refl) '+step+'\n      '+compare(left,right,forward,dead)+')'

def main(key):
    a,b=parts(p[key][2]),parts(q[key][2])
    ini,outer=flatten_bodies(a[-1])
    new_ini,new_loop=flatten_bodies(b[-1])
    assert ini==new_ini and outer[0]=='block' and new_loop[0]=='loop'
    [loop]=flatten_bodies(outer[1])
    assert loop[0]=='loop'
    mid_body,proving=propagate(flatten_bodies(loop[1]))
    mid_loop=['loop',seq(mid_body)]
    inter=seq([ini,['block',seq([mid_loop])]])
    draft=seq([ini,mid_loop])
    # Remove pure alias definitions to a fixed point, including aliases
    # that only feed other dead definitions. AnTT checks purity again.
    def all_statements(tree):
        if tree[0]=='seq':
            yield tree[1]
        for child in tree[1:]:
            yield from all_statements(child)

    def reads(tree):
        if tree[0]=='copy':
            yield int(tree[1][0])
        for child in tree[1:]:
            yield from reads(child)

    # Recursive statement bodies are traversed by all_statements. Use just
    # the immediate operands here so a removed nested alias stops counting.
    def shallow(st):
        if st[0] in ('block','loop'):
            return []
        if st[0]=='cond':
            return st[1:2]
        return st[1:]

    stmts=list(all_statements(draft))
    candidates={int(st[1][0]) for st in stmts
                if st[0]=='assign' and st[2][0] in ('operand','address_of')}
    dead=set()
    while True:
        used={name for st in stmts
              if st[0]!='assign' or int(st[1][0]) not in dead
              for term in shallow(st) for name in reads(term)}
        more=candidates-used
        if more==dead:
            break
        dead=more
    forward={}
    finish=compare(draft,b[-1],forward,dead)
    backward={v:k for k,v in forward.items()}
    assert len(backward)==len(forward)==12 and not dead.intersection(forward)
    old_mod,old_idx,_=p[key]; new_mod,new_idx,_=q[key]
    control='(moves_on at_end falls)'
    for st in reversed(mid_body):
        if st[0]=='cond':
            [action]=flatten_bodies(st[2])
            if action[0]=='return':
                branch=f'(takes_first (at_start skip) (ends {render(action)} refl))'
            else:
                assert action==['exit',['0']]
                branch='(moves_on (at_exit 0 skip) (jumps 0))'
            prefix=f'keep_guard {render(st[1])} {branch}'
        else:
            prefix=f'prepend {render(st)} refl'
        control=f'({prefix}\n      {control})'
    parts_={
      'ORIGINAL':f'Mir{old_mod} use item{old_idx}', 'RESULT':f'Mir{new_mod} use item{new_idx}', 'ROW':hex(key),
      'INIT':render(ini),'MIDLOOP':render(seq(mid_body)), 'MID':render(inter),'DRAFT':render(draft),
      'PROPAGATE':proving, 'CONTROL':control, 'FINISH':finish,'FORWARD':listing(forward),'BACKWARD':listing(backward),
      'TYPED':product(['(refl, refl)' if i in forward else 'tt' for i in range(max(forward)+1)])
    }
    template=Path(sys.argv[2]).read_text()
    for label,val in parts_.items():template=template.replace('@'+label+'@',val)
    Path(sys.argv[3]).write_text(template)
    print(hex(key), 'removed locals',sorted(dead),'mapped locals',sorted(forward.items()))
if __name__=='__main__':main(int(sys.argv[1],0))
