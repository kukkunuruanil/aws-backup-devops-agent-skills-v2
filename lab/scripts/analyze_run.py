import json,glob,sys,re
from datetime import datetime
label,hook=sys.argv[1],sys.argv[2]
d="/tmp/opsagent-export-run/"+label
def p(s): return datetime.fromisoformat(s.replace("Z","+00:00"))
t=json.load(open(d+"/task.json")); t=t.get("task",t)
j=json.load(open(glob.glob(d+"/journal-*.json")[0])); recs=j["records"] if isinstance(j,dict) else j
recs.sort(key=lambda r:r["createdAt"]); t0=p(hook+"+00:00")
def c(r):
    x=r["content"]
    if isinstance(x,dict): return x
    try: return json.loads(x)
    except Exception: return {"raw":x}
print("=====",label,{k:t.get(k) for k in ("taskId","status","createdAt","updatedAt")})
for r in recs:
    if r["recordType"]=="thread_reply":
        x=c(r); dt=(p(r["createdAt"])-t0).total_seconds()
        print(f"+{int(dt//60)}m{int(dt%60):02d}s [{x.get('kind')}] {x.get('title','')[:120]}")
        print("      ",(x.get("body_markdown") or "")[:600].replace("\n"," "))
seen={}
for r in recs:
    if r["recordType"]=="finding": x=c(r); seen[x["id"]]=x
for x in seen.values(): print("FINDING",x.get("finding_type"),x.get("resolution",""),"|",x["title"][:90],"|",x.get("description","")[:380])
for r in recs:
    if r["recordType"]=="investigation_gap": x=c(r); print("GAP",x["title"][:80],"|",x["description"][:300])
mm=[r for r in recs if r["recordType"]=="mitigation_summary_md"]
if mm:
    x=mm[-1]["content"]; x=x if isinstance(x,str) else json.dumps(x); print("MITIGATION:",x[:900].replace("\n"," "))
ld=set(); mem=set()
for r in recs:
    if r["recordType"]=="message":
        s=json.dumps(r["content"])
        ld|=set(re.findall(r"loaded /aidevops/skills/[^\"\\ ]+",s)); mem|=set(re.findall(r"/aidevops/memory/[a-z\-]+/[^\"\\ ]*",s))
print("SKILLS LOADED:",sorted(ld)); print("MEMORIES READ:",sorted(mem)[:8])
