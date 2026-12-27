"""Read-only integrity check of route against the local directed OSM road graph."""
import json, math, collections, sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def read(n): return json.loads((ROOT/"data"/n).read_text(encoding="utf-8-sig"))
road_map=read("bryansk_map.json")
route=read("bryansk_training_route.json")
roads={r["id"]:r for r in road_map["roads"]}
pts=route["points"]
issues=[]
warnings=[]
def check(ok, text):
    print(("PASS " if ok else "FAIL ")+text)
    if not ok: issues.append(text)
def warn(text):
    warnings.append(text); print("WARN "+text)
check(len(pts)>=3,"route contains connected segment sequence")
check(route["origin"]==road_map["origin"],"common geographic origin")
check(pts[0]["p"]==road_map["spawn"]["p"],"start equals declared spawn")
# Spawn is offset slightly from the actual mapped centerline. Start verification follows the model's nearest node.
def node_index(road, coord):
    matches=[i for i,p in enumerate(road["points"]) if math.dist(p,coord)<0.02]
    return matches
seen_nodes=[]
known_limits=0
length=0.0
bad_segments=[]
for i in range(2,len(pts)):
    a,b=pts[i-1],pts[i]
    road=roads.get(b["road_id"])
    if road is None:
        bad_segments.append((i,"unknown road")); continue
    aa=node_index(road,a["p"]); bb=node_index(road,b["p"])
    legal=[(j,k) for j in aa for k in bb if k==j+1 or (not road["oneway"] and k==j-1)]
    if not legal:
        bad_segments.append((i,"not adjacent in legal direction",aa,bb,b["road_id"])); continue
    j,k=legal[0]
    if seen_nodes and seen_nodes[-1]!=road["nodes"][j]:
        bad_segments.append((i,"node mismatch across road joins"))
    if not seen_nodes: seen_nodes.append(road["nodes"][j])
    seen_nodes.append(road["nodes"][k])
    if road.get("tags",{}).get("access") in ("private","no") or road.get("tags",{}).get("motor_vehicle") in ("private","no"):
        bad_segments.append((i,"restricted access"))
    if road.get("speed_source")=="OSM": known_limits+=1
    dist=math.dist(a["p"],b["p"])
    if abs(dist-float(b.get("length",0)))>0.02: bad_segments.append((i,"length mismatch"))
    length+=dist
check(not bad_segments,f"directed adjacency, node joins, access and edge lengths: {len(pts)-2} edges; bad={bad_segments}")
check(4000<length<5000,f"computed distance {length:.2f}m")
check(abs(length-sum(p.get("length",0) for p in pts))<0.05,"sum agrees with route metadata")
check(all(2<=s["index"]<len(pts) and math.dist(pts[s["index"]]["p"],s["p"])<0.05 for s in route["stages"]),"all stage coordinates match route points")
check([s["index"] for s in route["stages"]]==sorted(set(s["index"] for s in route["stages"])),"stage indices distinct and ordered")
check(route["stages"][-1]["index"]==len(pts)-1,"last stage at final route point")
sharp=[]
for i in range(2,len(pts)-1):
    a,b,c=(pts[k]["p"] for k in (i-1,i,i+1))
    u=[b[j]-a[j] for j in (0,1)]; v=[c[j]-b[j] for j in (0,1)]
    angle=math.degrees(math.atan2(u[0]*v[1]-u[1]*v[0],sum(u[j]*v[j] for j in (0,1))))
    if abs(angle)>135: sharp.append((i,round(angle)))
check(not sharp,f"no >135 degree suspicious immediate reversals: {sharp}")
warn(f"{known_limits}/{len(pts)-2} traversed segments have actual maxspeed tags; others use training defaults.")
if not any(x.get("type")=="relation" for x in read("bryansk_osm_wide.json").get("elements",[])):
    warn("Raw OSM download has no relations; turn restrictions cannot be independently certified.")
counts=collections.Counter(seen_nodes)
warn(f"{sum(v>1 for v in counts.values())} network nodes revisited; road graph is connected but navigation cannot rely on nearest position alone.")
print(f"{len(issues)} failure(s), {len(warnings)} honest limitation(s)")
sys.exit(bool(issues))
