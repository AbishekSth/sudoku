import random, json, time, itertools
R=[[r*9+c for c in range(9)] for r in range(9)]; C=[list(x) for x in zip(*R)]
B=[[(br+r)*9+bc+c for r in range(3) for c in range(3)] for br in (0,3,6) for bc in (0,3,6)]
U=R+C+B; P=[set().union(*[u for u in U if i in u])-{i} for i in range(81)]
def cands(g): return [set() if g[i] else set(range(1,10))-{g[j] for j in P[i]} for i in range(81)]
def solve(g,lim=2,rnd=False):
    c=cands(g); e=[i for i in range(81) if not g[i]]
    if not e: return [g[:]]
    i=min(e,key=lambda k:len(c[k])); out=[]; d=list(c[i])
    if rnd: random.shuffle(d)
    for v in d:
        g[i]=v; out+=solve(g,lim-len(out),rnd); g[i]=0
        if len(out)>=lim: break
    return out
def grade(p):
    g=p[:]; c=cands(g); top=0
    def put(i,v):
        g[i]=v; c[i]=set()
        for j in P[i]: c[j].discard(v)
    def cut(cells,vals):
        hit=False
        for i in cells:
            if c[i]&vals: c[i]-=vals; hit=True
        return hit
    def singles():
        for i in range(81):
            if len(c[i])==1: put(i,min(c[i])); return True
        for u in U:
            for v in range(1,10):
                s=[i for i in u if v in c[i]]
                if len(s)==1: put(s[0],v); return True
    def pointing():
        for a in U:
            for v in range(1,10):
                s={i for i in a if v in c[i]}
                for b in U:
                    if s and a!=b and s<=set(b) and cut(set(b)-s,{v}): return True
    def subset(n):
        for u in U:
            for s in itertools.combinations([i for i in u if c[i]],n):
                vals=set().union(*[c[i] for i in s])
                if len(vals)==n and cut(set(u)-set(s),vals): return True
    def xwing():
        for lines,cross in ((R,C),(C,R)):
            for v in range(1,10):
                pos=[tuple(k for k,i in enumerate(l) if v in c[i]) for l in lines]
                for a,b in itertools.combinations(range(9),2):
                    if len(pos[a])==2 and pos[a]==pos[b] and cut([cross[k][n] for k in pos[a] for n in range(9) if n not in (a,b)],{v}): return True
    while 0 in g:
        if singles(): continue
        if pointing() or subset(2): top=max(top,1); continue
        if subset(3) or xwing(): top=2; continue
        return None
    return top
def make(floor):
    s=solve([0]*81,1,True)[0]; p=s[:]; n=81
    for i in random.sample(range(41),41):
        if n<=floor: break
        old=p[i],p[80-i]; p[i]=p[80-i]=0
        if len(solve(p,2))==1: n=81-p.count(0)
        else: p[i],p[80-i]=old
    return p,s,81-p.count(0)
if __name__=="__main__":
    out={k:[] for k in ("easy","medium","hard","expert")}; WANT=300; t=time.time()
    while time.time()-t<200 and any(len(v)<WANT for v in out.values()):
        floor=random.choice([40,32,22,22,22]); p,s,n=make(floor); g=grade(p)
        if g is None: continue
        k=("easy" if n>=38 else "medium") if g==0 else ("hard" if g==1 else "expert")
        if len(out[k])<WANT: out[k].append(["".join(map(str,p)),"".join(map(str,s))])
    json.dump(out,open("data/puzzles.json","w"),separators=(",",":"))
    print({k:len(v) for k,v in out.items()})
