#!/usr/bin/env python3
# thin.py N: makes the numbered corpora that Gen.lean writes into one DecodeCorpus.antt and one ExecCorpus.antt.
# It keeps at most N words of each shape: the decoded instruction, without its numbers. Without N, it only counts.
import collections, glob, os, re, sys
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../antt/AArch64/Conformance/')
def tests(k):
    out=[]
    for f in sorted(glob.glob(R+k+'Corpus[0-9]*.antt'),key=lambda p:int(re.findall(r'\d+',p)[-1])):
        for b in open(f).read().split('\n\n')[1:]:
            b=b.strip('\n')
            if not b: continue
            m=re.match(r'\w0x([0-9a-f]+) : ',b); assert m,(f,b[:80]); out.append((m.group(1),b))
    return out
D,X=tests('Decode'),dict(tests('Exec'))
def key(b):
    r=b.split('≡',1)[1].split('\n')[0]
    return re.sub(r'0x[0-9a-f]+ # \d+','#',r)
g=collections.defaultdict(list)
for w,b in D: g[key(b)].append((w,b))
print(len(D),len(X),'shapes',len(g)); 
for n in (1,2,3,5): print(n,sum(min(n,len(v)) for v in g.values()))
if len(sys.argv)>1:
    n=int(sys.argv[1]); keep=[t for v in g.values() for t in v[:n]]; keep.sort(key=lambda t:int(t[0],16))
    def uses(k):
        u=collections.defaultdict(set)
        for f in glob.glob(R+k+'Corpus[0-9]*.antt'):
            for m in re.finditer(r'^use (\S+)\.\{([^}]*)\}',open(f).read(),re.M):
                u[m.group(1)]|={x.strip() for x in m.group(2).split(',')}
        return u
    def write(k,head,blocks):
        body='\n\n'.join(blocks); toks=set(re.findall(r'[A-Za-z_][A-Za-z0-9_-]*',body)); out=[]
        for mod,names in sorted(uses(k).items()):
            ns=sorted(x for x in names if '◌' in x or x=='[]' or x in toks)
            if ns: out.append('use %s.{%s}'%(mod,', '.join(ns)))
        text=head+'\n'.join(out)+'\n\n'+body+'\n'
        for f in glob.glob(R+k+'Corpus[0-9]*.antt'): os.remove(f)
        open(R+k+'Corpus.antt','w').write(text)
    write('Decode','-- Written by the DeepMind decoder through arm64-model/conformance/Gen.lean, and thinned by thin.py.\n-- `decode w` is what Lean gives, for up to %d words of each shape of instruction.\n'%n,[b for _,b in keep])
    write('Exec','-- Written by the DeepMind model through arm64-model/conformance/Gen.lean, and thinned by thin.py.\n-- `execInstPure` from `start` is what Lean gives. Each test lists the observed values that differ from `start`.\n',[X[w] for w,_ in keep if w in X])
