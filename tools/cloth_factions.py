import re, sys, collections, json
exec(open("cbor_peek.py").read().split("item=sys.argv[2]")[0])
fac=collections.defaultdict(list)
for k in meta:
    m=re.match(r"X-Npc-(\d+)-S$",k)
    if not m: continue
    s=field(k)
    if not isinstance(s,dict): continue
    n=s.get(1); n=n.decode() if isinstance(n,bytes) else str(n)
    if 13 in s: continue   # friendly to someone: not a mob to farm
    lo,hi=s.get(4,0),s.get(5,0)
    if not (1<=hi<=73): continue
    has=("X-Npc-%s-7"%m.group(1)) in meta
    if not has: continue
    fac[s.get(12)].append((n,lo,hi,int(m.group(1))))
out=[]
for f,l in sorted(fac.items(), key=lambda x:-len(x[1])):
    out.append((f,len(l),[x[0] for x in l[:7]]))
json.dump({str(f):[list(x) for x in l] for f,l in fac.items()}, open("factions.json","w"))
for f,c,names in out: print(f,c,"; ".join(names))
