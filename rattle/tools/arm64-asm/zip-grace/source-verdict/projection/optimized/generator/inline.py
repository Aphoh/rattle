#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Generate checked inlining candidates for nullary straight-line constructor calls."""
from pathlib import Path
from issuer import parse, elements, items, listing, product, statement, expr
from copy import deepcopy
import re,sys
root=Path(sys.argv[1]).resolve()/'rattle/tools/arm64-asm/proofs'
def table(project):
    src=root/project/'src'
    index=items(src/'Crates.antt')
    def load(k):
        m,n=index[k]
        v=re.search('^item'+n+' = (.*)$',(src/('Mir'+m+'.antt')).read_text(),re.M)[1].replace("M.","")
        mat=re.fullmatch(r'record \{generics = (.*?); parameters = (.*?); result = (.*?); variables = (.*?); body = (.*?); \}',v)
        assert list(elements(parse(mat[2])))==[]
        types=list(elements(parse(mat[4])))
        b=parse(mat[5])
        ops=[]
        while b[0]=='seq':
            ops.append(b[1])
            b=b[2]
        assert b==['skip'] and ops[-1][0]=='return'
        return f'Mir{m} use item{n}',types,ops
    return load
source=table('zip-optimizer-check')
target=table('zip-complete-mir-check')
def lit(x):return int(x[0])
def body(ops):
    t=['skip']
    for op in reversed(ops):t=['seq',op,t]
    return t
def render(x):
    head=x[0]
    if head.isdecimal():return head
    if head=='nil':return '[]'
    if head=='cons':
        return '[ '+', '.join(render(z) for z in elements(x))+' ]'
    if not x[1:]:return 'M.'+head
    return '(M.'+head+' '+' '.join(map(render,x[1:]))+')'
def copied(op,mapping):
    def visit(x):
        if x[0] in ('assign','copy'):return [x[0],[str(mapping[lit(x[1])])],*map(visit,x[2:])]
        return [x[0],*map(visit,x[1:])]
    return visit(op)
def steps(ops):
    text='copy_nothing'
    for op in reversed(ops):
        text='(copy_next (refl, refl) '+statement(op)+'\n          '+text+')'
    return text
def typed(forward):
    return product(["(refl, refl)" if x in forward else "tt" for x in range(max(forward,default=-1)+1)])
def main(k):
    old,ots,before=source(k)
    new,nts,after=target(k)
    imports=[f'from ZipGraceOptimizer.{old} as original',f'from ZipGraceCompleteMir.{new} as result','use RattleLanguage.Syntax as M']
    # Preserve caller local numbers. Inlined blocks each get a disjoint offset.
    live={lit(op[1]) for op in before[:-1] if op[0] in ('assign','call')}
    assert live==set(range(len(live)))
    rename={x:x for x in live}
    middle=[None]*len(live)
    expanded=[]
    dest={}
    work=[]
    joined=set()
    calls=[]
    helpers={}
    i=0
    for op in before:
        if op[0]=='call':
            assert op[2][0]=='function' and op[2][2]==['nil'] and op[3]==['nil']
            caller=lit(op[1])
            hid=lit(op[2][1])
            helper,htypes,hs=source(hid)
            if hid not in helpers:
                helpers[hid]='helper_'+str(len(helpers))
                imports.append(f'from ZipGraceOptimizer.{helper} as {helpers[hid]}')
            name=helpers[hid]
            assert all(s[0]=='assign' for s in hs[:-1]) and hs[-1][1][0]=='copy'
            first=len(middle)
            locals_=deepcopy(htypes)
            y=lit(hs[-1][1][1])
            assert y==lit(hs[-2][1])
            copy=[]
            local={}
            start=len(expanded)
            for src in hs[:-1]:
                assert after[i][0]=='assign'
                old_x=lit(src[1])
                x=lit(after[i][1])
                local[x]=first+old_x
                locals_[old_x]=nts[x]
                copy.append(copied(after[i],local))
                if src is hs[-2]:
                    dest[x]=caller; middle[caller]=nts[x]
                    joined.add(i)
                else:
                    dest[x]=first+old_x
                i+=1
            middle+=locals_
            expanded+=copy
            expanded.append(['assign',[str(caller)],['operand',['copy',[str(first+y)]]]])
            idx=len(calls)
            calls.append((name,hid,first,len(htypes)))
            work.append(('inline',idx,name,start,len(copy),steps(copy)))
        elif op[0]=='assign':
            assert after[i][0]=='assign'
            y=lit(op[1]); x=lit(after[i][1])
            dest[x]=y; middle[y]=nts[x]
            mid=copied(after[i],dest)
            expanded.append(mid);work.append(('next',statement(mid)))
            i+=1
        elif op[0]=='return':
            assert after[i][0]=='return'
            mid=copied(after[i],dest)
            expanded.append(mid);work.append(('next',statement(mid)))
            i+=1
        else:raise ValueError(op)
    assert i==len(after) and len(dest)==len(nts)==len(set(dest.values())) and None not in middle
    out='\n'.join(imports)+'\n'+Path('header.antt').read_text()
    out+='''

abbrev pub original_id : ℕ
original_id = '''+hex(k)+'''

abbrev pub expanded : Function
expanded = record result {
    variables = [ '''+', '.join(render(x) for x in middle)+''' ];
    body = '''+render(body(expanded))+''';
}

abbrev pub forward : Numbering
forward = '''+listing(rename)+'''

abbrev pub offers : Program
offers = offering compacted (λ _. none) compacted.functions

abbrev pub h : Host
h = host_of offers picked expanded (environment expanded)

abbrev pub g : Guest
g = guest_of original (environment original) (number forward) (λ _. false) 0 to_caller
'''
    starts='(record { has_terms = refl; has_layouts = refl })'
    for idx,(name,hid,first,nvars) in enumerate(calls):
        out+=f'''
abbrev pub call_{idx} : Inlining h g (function {hid} [])
call_{idx} = record {{
    callee = plain_callee {hid};
    f = {name}; terms = environment {name};
    first = {first}; has_block = false;
    is_named = refl;
    is_defined = refl;
    starts = {starts};
    is_later = (grind, λ x y _ found.
        under_bound {first} forward {product(['grind']*len(rename))} x y found);
}}
'''
    steps1='copy_nothing'
    for part in reversed(work):
        if part[0]=='next':
            steps1='(copy_next (refl, refl) '+part[1]+'\n        '+steps1+')'
        else:
            _,idx,name,start,count,proof=part
            _,_,first,nvars=calls[idx]
            steps1=f'''(inline_body
          {{start = prefix {count} {name}.body}} {{ending = suffix {count} {name}.body}}
          {{body = prefix {count} (suffix {start} expanded.body)}}
          {{last = prefix 1 (suffix {start+count} expanded.body)}} {{new = suffix {start+count+1} expanded.body}}
          call_{idx} refl no_pairs
          (placed_at_offset h {name} (environment {name}) {first} {product(['refl']*nvars)})
          refl
          {proof}
          (last_return skip (same_copy refl))
          {steps1})'''
    out+=f'''
pub inline_copies : Copies h g 0 original.body expanded.body
inline_copies =
    {steps1}

pub inline_check : CopiesAt offers picked original [] expanded []
inline_check =
    certify_again original expanded [] picked forward forward offers (λ _. false)
        {starts} {starts}
        tt no_pairs refl {typed(rename)}
        inline_copies

pub inlined : Derived compacted picked (plain_callee original_id) expanded
inlined =
    after_copying (λ _. none) compacted.functions
       (as_written original_id original (environment original) refl {starts})
       (λ _ f absent. absurd (none-ne-some f absent))
       (λ id f found. as_shared id f found)
       inline_check

abbrev pub finishing : Program
finishing = offering compacted (λ _. none) (λ _. none)

abbrev pub finish_locals : Numbering
finish_locals = {listing({y:x for x,y in dest.items()})}
'''
    steps2='copy_nothing'
    for i,op in reversed(list(enumerate(after))):
        if i in joined:
            steps2='(join_assignment (refl, refl) refl refl '+expr(op[2])+'\n        '+steps2+')'
        else:
            steps2='(copy_next (refl, refl) '+statement(op)+'\n        '+steps2+')'
    out+=f'''
pub finish_check : CopiesAt finishing picked expanded [] result []
finish_check =
    certify_again expanded result [] picked finish_locals {listing(dest)}
       finishing (removed finish_locals)
       {starts} {starts}
       tt no_pairs refl {typed({y:x for x,y in dest.items()})}
       {steps2}

pub table_row : Row original_id
table_row =
    (result, refl, after_copying (λ _. none) (λ _. none) inlined
       (λ _ f absent. absurd (none-ne-some f absent))
       (λ _ f absent. absurd (none-ne-some f absent))
       finish_check)
'''
    pre,extra=Path('supplement.antt').read_text().split('abbrev pub after_table_ids')
    out=pre+out+'\nabbrev pub after_table_ids'+extra
    pre,adapter=Path('adapters.antt').read_text().split('pub slice_derived')
    out=pre+out+'\npub slice_derived'+adapter
    Path('src/Lib.antt').write_text(out)
    print(f'caller {k:016x}, {len(calls)} calls, {len(helpers)} helpers, {len(middle)} locals, {len(expanded)} intermediate statements, {len(after)} final statements, {len(joined)} joins')
if __name__=='__main__': main(int(sys.argv[2],0))
