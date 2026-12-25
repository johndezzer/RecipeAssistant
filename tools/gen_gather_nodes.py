import re, sys, collections
exec(open("cbor_peek.py").read().split("item=sys.argv[2]")[0])
def nm(s):
    if isinstance(s,dict): s=s.get(1)
    if isinstance(s,list): s=s[0] if s else None
    return s.decode() if isinstance(s,bytes) else s
HERBS={"Peacebloom","Silverleaf","Earthroot","Mageroyal","Briarthorn","Stranglekelp","Bruiseweed","Wild Steelbloom",
"Grave Moss","Kingsblood","Liferoot","Fadeleaf","Goldthorn","Khadgar's Whisker","Wintersbite","Firebloom","Purple Lotus",
"Arthas' Tears","Sungrass","Blindweed","Ghost Mushroom","Gromsblood","Golden Sansam","Dreamfoil","Mountain Silversage",
"Plaguebloom","Icecap","Black Lotus","Bloodthistle","Felweed","Dreaming Glory","Ragveil","Terocone","Flame Cap",
"Ancient Lichen","Netherbloom","Nightmare Vine","Mana Thistle","Netherdust Bush"}
def is_node(n): return n in HERBS or re.search(r" (Vein|Deposit)$", n) is not None
objname={}; objpts={}
for k in meta:
    m=re.match(r"X-Object-(\d+)-S$",k)
    if m:
        o=int(m.group(1)); n=nm(field(k))
        if n and is_node(n):
            objname[o]=n
            sp=field("X-Object-%d-4"%o); objpts[o]=sum(len(v) for v in sp.values()) if isinstance(sp,dict) else 0
byname=collections.defaultdict(list)
for o,n in objname.items():
    if objpts[o]>0: byname[n].append(o)
out={}
for k in meta:
    m=re.match(r"X-Item-(\d+)-S$",k)
    if not m: continue
    it=int(m.group(1)); iname=nm(field(k))
    names=set()
    if iname in HERBS: names.add(iname)
    for o in field("X-Item-%d-3"%it) or []:
        if o in objname: names.add(objname[o])
    ids=sorted(o for n in names for o in byname.get(n,[]))
    if ids: out[it]=(iname,sorted(names),ids)
lines=["-- Professions Assistant: what is gathered (herbs, ore, stone, the gems and the","-- herbs found with them) and its nodes, QuestieDB's object ids (from","-- tools/, QuestieDB's data). Only these nodes stand for such an item: not","-- chests, not mobs, not vendors (user, 2026-12-13).","local _, ns = ...","ns.GatherNodes = {"]
for it in sorted(out):
    n,names,ids=out[it]
    lines.append("\t[%d] = { %s }, -- %s: %s"%(it,", ".join(map(str,ids)),n,", ".join(names)))
lines.append("}")
open(sys.argv[2],"w",encoding="utf-8",newline="\n").write("\n".join(lines)+"\n")
print(len(out)); print("\n".join(lines[6:]))
