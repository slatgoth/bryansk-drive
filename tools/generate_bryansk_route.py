import json, math, heapq, collections
from pathlib import Path
p=Path('data/bryansk_map.json')
d=json.loads(p.read_text(encoding="utf-8-sig"))
roads={r['id']:r for r in d['roads']}
points={}; g=collections.defaultdict(list)
for r in d['roads']:
    if r.get('tags',{}).get('access') in ('private','no') or r.get('tags',{}).get('motor_vehicle') in ('private','no'): continue
    for a,q in zip(r['nodes'],r['points']): points[a]=q
    for a,b,q1,q2 in zip(r['nodes'],r['nodes'][1:],r['points'],r['points'][1:]):
        if a==b: continue
        length=math.dist(q1,q2)
        # Prioritize actual streets; service roads usable as connectors but not shortcuts.
        weight=length*(1.6 if r['kind']=='service' else 1)
        g[a].append((b,weight,r['id'],length))
        if not r['oneway']: g[b].append((a,weight,r['id'],length))
def nearest(p,road_id=None):
    nodes=roads.get(road_id,{}).get('nodes',points)
    return min((i for i in nodes if i in g),key=lambda i:math.dist(p,points[i]),default=None)
def shortest(a,b):
    if a==None or b==None: return None
    h=[(0,a)]; dist={a:0}; prev={}
    while h:
        c,x=heapq.heappop(h)
        if c!=dist[x]: continue
        if x==b:
            out=[]
            while x!=a:
                f,r,l=prev[x];out.append((x,r,l)); x=f
            return out[::-1]
        for n,w,r,l in g[x]:
            nc=c+w
            if nc<dist.get(n,float('inf')):
                dist[n]=nc;prev[n]=(x,r,l);heapq.heappush(h,(nc,n))
    return None
start=nearest(d['spawn']['p'],d['spawn']['road_id'])
print('start',start,points[start], d['spawn'])
current=start
result=[{'p':d['spawn']['p'],'road_id':d['spawn']['road_id'],'name':d['spawn']['road_name']},{'p':points[start],'road_id':d['spawn']['road_id'],'name':d['spawn']['road_name']}]
# Several real, reachable street targets, selected to practice driving through central Fokinsky junctions.
used=set(); stages=[]
for kind,northwest in [('crossing',[-340,1030]),('traffic_signals',[-160,1093]),('crossing',[-797,960]),('traffic_signals',[-1380,790]),('crossing',[-220,1065])]:
    candidates=sorted((t for t in d['exam_targets'] if t['kind']==kind),key=lambda t:math.dist(t['p'],northwest))
    for t in candidates:
        node=nearest(t['p'],t.get('road_id'))
        if node==None or node in used: continue
        path=shortest(current,node)
        if not path or sum(v[2] for v in path)<40:continue
        for n,r,l in path:
            result.append({'p':points[n],'road_id':r,'name':roads[r]['name'],'length':l})
        used.add(node); current=node
        stages.append({'index':len(result)-1,'kind':kind,'p':t['p'],'road':roads.get(t.get('road_id'),{}).get('name',''),'source':t.get('source')})
        break
print('stages',stages,'distance',sum(x.get('length',0) for x in result),'nodes',len(result))
Path('data/bryansk_training_route.json').write_text(json.dumps({'source':'OpenStreetMap contributors; ODbL 1.0; training route generated from directed graph, NOT official examination route','origin':d['origin'],'points':result,'stages':stages},ensure_ascii=False,indent=2),encoding='utf-8')

