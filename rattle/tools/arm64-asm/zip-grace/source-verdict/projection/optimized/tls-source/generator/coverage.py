from scan import rows,p,q,parts,flatten_bodies
from collections import Counter
def kinds(t):
    yield t[0]
    for a in t[1:]: yield from kinds(a)
counts=Counter()
for row in rows:
    key=int(row['id_hex'],16)
    if key in (0x24ef6f9b11240ea6,0xbe2b65b7b0893bc1):
        continue
    counts['open_rows']+=1
    if key not in p or not parts(p[key][2]):continue
    left,right=(parts(m[key][2])[-1] for m in (p,q))
    l,r=(list(map(lambda x:x[0],flatten_bodies(x))) for x in (left,right))
    if l==['assign','block'] and r==['assign','loop']:
        counts['top_shape']+=1
        [assign,outer]=flatten_bodies(left)
        [new_assign,new_loop]=flatten_bodies(right)
        if assign!=new_assign:continue
        body=flatten_bodies(outer[1])
        if len(body)!=1 or body[0][0]!='loop':continue
        counts['full_shape']+=1
        native=l.count('thread_local_pointer') or 'thread_local_pointer' in set(kinds(left))
        print(row['id_hex'], row['native_symbol'], row['captured_name'], 'TLS' if native else '', sep='\t')
    if any(s=='thread_local_pointer' for s in kinds(left)):counts['thread_local_pointer_source']+=1
print(dict(counts))
