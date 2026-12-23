import json
import sys
from scan import q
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
def copying(old,new,forward,dead):
    if old==new==['skip']:return 'copy_nothing'
    assert old[0]=='seq'
    s,tail=old[1:]
    if s[0]=='assign' and int(s[1][0]) in dead:
        return f'(drop_assignment refl refl {copying(tail,new,forward,dead)})'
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
        proof=f'(copy_{s[0]} {copying(s[1],t[1],forward,dead)})'
    elif s[0]=='cond':
        match(s[1],t[1])
        proof=f'(copy_cond {issuer.operand(t[1])} {copying(s[2],t[2],forward,dead)} {copying(s[3],t[3],forward,dead)})'
    else:
        match(s,t)
        proof=issuer.statement(t)
    return f'(copy_next (refl, refl) {proof}\n        {copying(tail,rest,forward,dead)})'
def control_sequence(xs,rest='(moves_on at_end falls)'):
    for s in reversed(xs):
        if s[0]=='cond':
            yes=control_sequence(flatten_bodies(s[2]))
            if s[3]==['skip']:
                rest=f'(keep_guard {render(s[1])} {yes}\n         {rest})'
            else:
                no=control_sequence(flatten_bodies(s[3]))
                rest=f'(keep_both {render(s[1])} {yes} {no}\n         {rest})'
        else:
            rest=f'(prepend {render(s)} refl\n         {rest})'
    return rest
def main():
    b=json.loads(Path('propagated.json').read_text())
    top=flatten_bodies(b)
    [loop]=flatten_bodies(top[-2][1])
    assert top[-2][0]=='block' and loop[0]=='loop' and top[-1][0]=='return'
    old_loop=flatten_bodies(loop[1])
    guard=old_loop[-1]
    assert guard[0]=='cond' and guard[3]==seq([['exit',['1']]])
    body=flatten_bodies(guard[2])
    new_loop=seq([*old_loop[:-1],['cond',guard[1],['skip'],guard[3]],*body])
    rearranged=seq([*top[:-2],['block',seq([['loop',new_loop]])],top[-1]])
    dead=dead_slots(rearranged)
    forward={0:0,1:1}
    finishing=copying(rearranged,parts(result[2])[-1],forward,dead)
    backward={y:x for x,y in forward.items()}
    assert len(forward)==len(backward)
    ctrl=f'(guard_with_exit {render(guard[1])} {{same = refl}} {control_sequence(body)})'
    loop_proof=control_sequence(old_loop[:-1],ctrl)
    top_proof=control_sequence(top[:-2],f'(preserve_block {render(top[-1])} refl {loop_proof})')
    assert top[-1][0]=='return'
    source=Path('generator/Finish.template').read_text()
    for tag,rep in {
        'ARRANGED':render(rearranged),'CONTROL':top_proof,
        'FORWARD':listing(forward),'BACKWARD':listing(backward),
        'TYPED':product(['(refl, refl)' if i in forward else 'tt' for i in range(max(forward)+1)]),
        'FINISH':finishing,
    }.items():source=source.replace('@'+tag+'@',rep)
    Path('src/Finish.antt').write_text(source)
    print('Removed dead address/alias locals',sorted(dead),'kept',sorted(forward.items()))
def reset():
    b=json.loads(Path('reset-propagated.json').read_text())
    dead=dead_slots(b)
    forward={0:0}
    result=q[0xcbf8c1f96859ff98]
    proof=copying(b,parts(result[2])[-1],forward,dead)
    backward={y:x for x,y in forward.items()}
    assert len(forward)==len(backward)
    source=Path('generator/Finish.template').read_text()
    header=source.split('abbrev prepend')[0].split('prepend :')[0]
    header=header.replace('ZipGraceCompleteMir.Mir2 use item18','ZipGraceCompleteMir.Mir1 use item6').replace('ZipShrink.Address','ZipShrink.ResetAddress')
    body=source[source.index('abbrev pub finishing'):source.index('pub shrink_derived')]
    body=body.replace('finishing picked middle','finishing picked propagated').replace('certify_again middle','certify_again propagated')
    body=body.replace('(refl, (refl, tt)) (next_pair refl (next_pair refl no_pairs))','(refl, tt) (next_pair refl no_pairs)')
    for tag,rep in {
        'FORWARD':listing(forward),'BACKWARD':listing(backward),
        'TYPED':product(['(refl, refl)' if i in forward else 'tt' for i in range(max(forward)+1)]),
        'FINISH':proof,
    }.items():body=body.replace('@'+tag+'@',rep)
    body+="""
pub reset_derived : Derived compacted picked (plain_callee 0xcbf8c1f96859ff98) result
reset_derived =
    after_copying (λ _. none) (λ _. none)
        inlined_and_propagated
        (λ _ f absent. absurd (none-ne-some f absent))
        (λ _ f absent. absurd (none-ne-some f absent))
        finish

pub exact_reset : Row 0xcbf8c1f96859ff98
exact_reset = (result, refl, reset_derived)
"""
    Path('src/ResetFinish.antt').write_text(header+body)
    print('Removed dead reset locals',sorted(dead),'kept',sorted(forward.items()))

if __name__=='__main__':
    reset() if sys.argv[1:]==['reset'] else main()
