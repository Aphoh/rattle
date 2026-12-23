import csv,re,sys
from pathlib import Path
sys.path.insert(0,'generator')
from issuer import parse,elements,items
base=Path(__import__("os").environ["PREPARED_SOURCE"]).resolve()/"rattle/tools/arm64-asm/proofs"
shared=Path(__file__).resolve().parents[1]
def source(name):
    src=base/name/'src'
    ix=items(src/'Crates.antt')
    terms={int(n):v.replace('M.','') for m in src.glob('Mir*.antt') for n,v in re.findall(r'^item(\d+) = (.+)$',m.read_text(),re.M)}
    return {k:(m,int(n),terms[int(n)]) for k,(m,n) in ix.items()}
def parts(v):
    m=re.fullmatch(r'record \{generics = (.*?); parameters = (.*?); result = (.*?); variables = (.*?); body = (.*?); \}',v)
    return (m[1], m[2], m[3], m[4], parse(m[5])) if m else None
def flatten_bodies(tree):
    if tree[0]=='seq':
        return flatten_bodies(tree[1]) + flatten_bodies(tree[2])
    return [tree] if tree != ['skip'] else []
p,q=source('zip-optimizer-check'),source('zip-complete-mir-check')
rows=list(csv.DictReader((shared/'extension/missing.tsv').open(),delimiter='\t'))
if __name__=='__main__':
    import difflib
    cand=[]
    for r in rows:
        k=int(r['id_hex'],16)
        if k in p and k in q and parts(p[k][2]) and parts(q[k][2]):
            old,new=[flatten_bodies(parts(a[k][2])[-1]) for a in (p,q)]
            cand.append((len(str(old))+len(str(new)),r['captured_name'],r['id_hex'],q[k][1],old,new))
    for size,name,key,idx,old,new in sorted(cand):
      print(size,idx,key,name)
      if size <= 2600:
        for x in difflib.unified_diff(list(map(str,old)),list(map(str,new)),n=0):
          if not x.startswith(('---','+++','@@')):print(x[:350])
