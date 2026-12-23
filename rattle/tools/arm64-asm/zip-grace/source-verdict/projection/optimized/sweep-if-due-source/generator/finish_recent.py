import json
from pathlib import Path
from inline_recent import render,seq,flatten_bodies,issuer,ordinary_step,result,parts
from issuer import listing,product

def atoms(t):
    yield t
    for a in t[1:]:yield from atoms(a)
def dead_slots(tree):
    st=[n[1] for n in atoms(tree) if n[0]=='seq']
    def shallow(s):
        if s[0] in ('block','loop'):return []
        if s[0]=='cond':return s[1:2]
        return s[1:]
    candidates={int(s[1][0]) for s in st if s[0]=='assign' and s[2][0] in ('operand','address_of')}
    dead=set()
    while True:
        refs={int(t[1][0]) for s in st if s[0]!='assign' or int(s[1][0]) not in dead
              for a in shallow(s) for t in atoms(a) if t[0]=='copy'}
        more=candidates-refs
        if more==dead:return dead
        dead=more
def copy_joins(tree,dead):
    reads={}
    for n in atoms(tree):
        if n[0]=='copy':
            reads[n[1][0]]=reads.get(n[1][0],0)+1
    joined=set()
    for n in atoms(tree):
        if n[0]!='seq' or n[1][0]!='assign' or n[2][0]!='seq':
            continue
        temporary=n[1][1][0]
        other=n[2][1]
        if other[0]=='assign' and other[2]==['operand',['copy',[temporary]]] and reads.get(temporary)==1 and int(other[1][0]) not in dead:
            joined.add(int(temporary))
    return joined

def copying(old,new,forward,dead,joins):
    if old==new==['skip']:return 'copy_nothing'
    assert old[0]=='seq'
    s,tail=old[1:]
    if s[0]=='assign' and int(s[1][0]) in joins:
        t,rest=new[1:]
        assert tail[0]=='seq' and tail[1][2]==['operand',['copy',s[1]]]
        joined=['assign',tail[1][1],s[2]]
        def same_shape(a,b):
            assert a[0]==b[0] and len(a)==len(b),(a,b)
            if a[0] in ('copy','assign','call'):
                x,y=int(a[1][0]),int(b[1][0])
                assert forward.setdefault(x,y)==y
                a,b=a[2:],b[2:]
            else:a,b=a[1:],b[1:]
            for xa,xb in zip(a,b):same_shape(xa,xb)
        same_shape(joined,t)
        return f'(join_assignment (refl, refl) refl refl {issuer.expr(t[2])} {copying(tail[2],rest,forward,dead,joins)})'
    if s[0]=='assign'  and int(s[1][0]) in dead:
        return f'(drop_assignment refl refl {copying(tail,new,forward,dead,joins)})'
    assert new[0]=='seq'
    t,rest=new[1:]
    assert s[0]==t[0],(s,t)
    def match(a,b):
        assert a[0]==b[0] and len(a)==len(b),(a,b)
        if a[0] in ('copy','assign','call'):
            x,y=int(a[1][0]),int(b[1][0])
            assert forward.setdefault(x,y)==y
            a,b=a[2:],b[2:]
        else:a,b=a[1:],b[1:]
        for xa,xb in zip(a,b):match(xa,xb)
    if s[0] in ('block','loop'):
        proof=f'(copy_{s[0]} {copying(s[1],t[1],forward,dead,joins)})'
    elif s[0]=='cond':
        match(s[1],t[1])
        proof=f'(copy_cond {issuer.operand(t[1])} {copying(s[2],t[2],forward,dead,joins)} {copying(s[3],t[3],forward,dead,joins)})'
    else:
        match(s,t)
        proof=issuer.statement(t)
    return f'(copy_next (refl, refl) {proof}\n        {copying(tail,rest,forward,dead,joins)})'
def arrange(t,allow_hoist=False):
    if t==['skip']:
        return t,'(moves_on at_end falls)'
    st,tail=t[1:]
    op,*args=st
    after,rest=arrange(tail,allow_hoist)
    if op=='cond':
        test,hot,cold=args
        if allow_hoist and tail==['skip'] and cold==seq([['exit',['1']]]) and hot!=['skip']:
            same,proof=arrange(hot)
            assert same==hot
            return ['seq',['cond',test,['skip'],cold],same],f'(guard_with_exit {render(test)} {{same = refl}} {proof})'
        a,yes=arrange(hot)
        b,no=arrange(cold)
        assert a==hot and b==cold
        return ['seq',st,after],f'(keep_both {render(test)} {yes} {no} {rest})'
    if op in ('block','loop'):
        body,proof=arrange(args[0],op=='loop')
        advance=f'(keep_block {proof} {rest})' if op=='block' else f'(keep_loop {proof} {rest})'
        return ['seq',[op,body],after],advance
    if op=='exit':
        assert tail==['skip']
        return t,f'(moves_on (at_exit {render(args[0])} skip) (jumps {render(args[0])}))'
    if op=='return':
        assert tail==['skip']
        return t,f'(takes_first (at_start skip) (ends {render(st)} refl))'
    return ['seq',st,after],f'(prepend {render(st)} refl {rest})'

def main():
    b=json.loads(Path('propagated.json').read_text())
    rearranged,ctrl=arrange(b)
    Path('arranged.json').write_text(json.dumps(rearranged)+'\n')
    dead=dead_slots(rearranged)
    joins=copy_joins(rearranged,dead) - dead
    forward={}
    finishing=copying(rearranged,parts(result[2])[-1],forward,dead,joins)
    backward={y:x for x,y in forward.items()}
    assert len(forward)==len(backward)
    source=Path('generator/Finish.template').read_text()
    for tag,rep in {
        'ARRANGED':render(rearranged),'CONTROL':ctrl,
        'FORWARD':listing(forward),'BACKWARD':listing(backward),
        'TYPED':product(['(refl, refl)' if i in forward else 'tt' for i in range(max(forward)+1)]),
        'FINISH':finishing,
    }.items():source=source.replace('@'+tag+'@',rep)
    Path('src/Finish.antt').write_text(source)
    print('Removed dead address/alias locals',sorted(dead),'joined',sorted(joins),'kept',sorted(forward.items()))
if __name__=='__main__':main()
