import csv,sys
from pathlib import Path
from scan import p,q,rows,parts,parse,elements,flatten_bodies
from issuer import pairs,product

def name_parts(defn):
    module,index,_=defn
    return f"Mir{module} use item{index}"

def scan_origins():
    with Path(sys.argv[1]).open() as records:
        return {int(r["function_id_hex"],16):int(r["source_id_hex"],16)
                for r in csv.DictReader(records,delimiter="\t")}

def c(i): return ['copy',[str(i)]]
def ref(i,args=['nil']): return ['function',[str(i)],args]
def index(s): return int(s[0])
def branch(x, tag):
    assert x[:2]==['arm',['cons',[str(tag)],['nil']]]
    return x[2:]
def args6():
    a=['nil']
    for i in reversed(range(6)): a=['cons',c(i),a]
    return a

def match(old,new):
    left,right=(parts(v[2]) for v in (old,new))
    assert left[1:3]==right[1:3]
    assert len(list(elements(parse(left[1]))))==6
    call,tag,dispatch,ret=flatten_bodies(left[-1])
    now,now_tag,now_dispatch,extract,now_ret=flatten_bodies(right[-1])
    assert call[0:2]==['call',['7']] and now[0:2]==['call',['6']]
    assert call[3]==now[3]==args6()
    specialized=index(now[2][1])
    assert now[2]==ref(specialized)
    assert call[2]==ref(index(call[2][1]),['cons',['known',['0']],['cons',['known',['1']],['nil']]])
    assert tag==['assign',['13'],['variant_of',c(7)]]
    assert now_tag==['assign',['7'],['variant_of',c(6)]]
    assert dispatch[:2]==['switch',c(13)] and now_dispatch[:2]==['switch',c(7)]
    hot,old_rest=branch(dispatch[2],0)
    newer,new_rest=branch(now_dispatch[2],0)
    assert newer==['skip']
    extract_old,copy_old=flatten_bodies(hot)
    assert extract_old==['assign',['8'],['extract',c(7),['0'],['0']]]
    assert extract==['assign',['9'],['extract',c(6),['0'],['0']]]
    assert copy_old==['assign',['6'],['operand',c(8)]]
    assert ret==['return',c(6)] and now_ret==['return',c(9)]
    cold,otherwise=branch(old_rest,1)
    new_cold,new_other=branch(new_rest,1)
    assert otherwise==new_other==['otherwise',['seq',['unreachable'],['skip']]]
    cold_call,trap=flatten_bodies(cold)
    new_cold_call,new_trap=flatten_bodies(new_cold)
    assert trap==new_trap==['unreachable']
    callee=index(cold_call[2][1])
    assert cold_call==['call',['9'],ref(callee),['nil']]
    assert new_cold_call==['call',['8'],ref(callee),['nil']]
    return specialized,callee

def main():
    origins=scan_origins()
    candidates=[]
    for row in rows:
        key=int(row['id_hex'],16)
        if key not in origins:
            continue
        source=origins[key]
        old,new=p[source],q[key]
        try: specialized,cold=match(old,new)
        except (AssertionError,IndexError,ValueError):continue
        assert specialized in origins
        assert key!=specialized
        candidates.append((key,old,new,specialized,cold))
    assert len(candidates)==1
    key,old,new,specialized,cold=candidates[0]
    src=Path(sys.argv[2]).read_text()
    substitutions={'ORIGINAL':name_parts(old),'RESULT':name_parts(new),'ROW':hex(key),
                   'CALLEE':hex(specialized),'COLD':str(cold),
                   'KEPT':product(['refl']*6),'PARAMS':pairs(['refl']*6),
                   'ARGUMENTS':pairs(['(same_copy refl)']*6),
                   'TYPED1':product(['(refl, refl)']*10+['tt']*3+['(refl, refl)']),
                   'TYPED2':product(['(refl, refl)']*9+['tt','(refl, refl)'])}
    for marker,val in substitutions.items():src=src.replace('@'+marker+'@',val)
    Path(sys.argv[3]).write_text(src)
    print(f'{key:016x}, specialize call {specialized:016x}, hoist sole falling case, join result copy')
if __name__=='__main__':main()
