from scan_open import *
from scan import elements
def arms(a):
    while a[0]=='arm':
        yield (tuple(x[0] for x in elements(a[1])),flatten_bodies(a[2]))
        a=a[3]
    assert a[0]=='otherwise'
    yield (None,flatten_bodies(a[1]))
def pattern(s,post=False):
    if s[0]!='seq' or s[1][0]!='switch':return None
    choices=list(arms(s[1][2]))
    falling=[(keys,body) for keys,body in choices if not body or body[-1][0] not in ('return','abort','unreachable','exit')]
    if len(falling)!=1:return None
    k,b=falling[0]
    if not k or (not post and not b) or (post and b):return None
    moved=flatten_bodies(s[2]) if post else b
    leading=[]
    for st in moved:
        if st[0]!='assign':break
        leading.append(st[2][0])
    return (tuple(keys for keys,_ in choices), k, tuple(leading)) if leading else None
def main():
 for row in rows:
    k=int(row['id_hex'],16)
    if k==table_new:continue
    a,b=parts(p[O.get(k,k)][2])[-1],parts(q[k][2])[-1]
    old=[hit for ast in nodes(a) if (hit:=pattern(ast))]
    new=[hit for ast in nodes(b) if (hit:=pattern(ast,True))]
    common=[(x,y) for x in old for y in new if x[:2]==y[:2] and y[2][:1]==x[2][:1]]
    if common:print(row['id_hex'],row['captured_name'],common)
if __name__=='__main__':main()
