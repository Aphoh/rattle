#!/usr/bin/env python3
from collections import Counter
from pathlib import Path
from scan import p,q,rows,parts,flatten_bodies
table_new=0x24ef6f9b11240ea6
O={0x564c54fd1385e9f3:0x4ebee7fdf15c4a18,
   0xbcdc55613ea67a70:0x0cc09faad35a5ddb,
   0xbe2b65b7b0893bc1:0xf41d6e15cf0cffc5}
def nodes(t):
    yield t
    for a in t[1:]:yield from nodes(a)
def stmts(t):
    return [a[1] for a in nodes(t) if a[0]=='seq']
def direct(t):
    return Counter(int(a[2][1][0]) for a in stmts(t) if a[0]=='call' and a[2][0]=='function')
def interesting(t):
    return Counter(a[0] for a in stmts(t) if a[0] not in ('assign','store'))
def effects(t):
    result=[]
    for s in stmts(t):
        if s[0]=='assign' and s[2][0]=='intrinsic':
            result.append(s[2][1][0])
    return Counter(result)
def format_ids(ids):
    return ','.join(f'{k:016x}*{v}' for k,v in sorted(ids.items()))
def family(old,new):
    old_direct,new_direct=direct(old),direct(new)
    lost,gained=old_direct-new_direct,new_direct-old_direct
    old_control,new_control=interesting(old),interesting(new)
    n_alias=sum(s[0]=='assign' and s[2][0]=='operand' for s in stmts(old))
    return (len(stmts(old)),len(stmts(new)),format_ids(lost),format_ids(gained),
            sum(lost.values()),sum(gained.values()),n_alias,
            str(+ (old_control-new_control)),str(+ (new_control-old_control)),
            str(+ (effects(new)-effects(old))))
def main():
    total=[]
    for row in rows:
        k=int(row['id_hex'],16)
        if k==table_new:continue
        src=O.get(k,k)
        b=parts(p[src][2])[-1]
        z=parts(q[k][2])[-1]
        total.append((row,src,family(b,z)))
    assert len(total)==73
    total.sort(key=lambda value:(value[2][0]+value[2][1],value[2][1]))
    print('row\tnative\told\tpost\tsource_id\tremoved_calls\tnew_calls\tremoved_count\tadded_count\told_operand_assigns\tremoved_control\tnew_control\tadded_intrinsic_cases\tname')
    for row,orig,(old,post,*data) in total:
        print(row['id_hex'],row['native_symbol'],old,post,f'{orig:016x}',*data,row['captured_name'],sep='\t')
if __name__=='__main__':main()
