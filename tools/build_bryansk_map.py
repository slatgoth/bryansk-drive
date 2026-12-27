import json, math, collections, random, re, pathlib, heapq
P=pathlib.Path(__file__).resolve().parents[1]
raw=json.loads((P/'data/bryansk_osm_wide.json').read_text(encoding='utf8'))
lat0,lon0=53.2216265,34.4416752
R=6371008.8
K=math.pi*R/180
xy=lambda p:[round((p['lon']-lon0)*K*math.cos(math.radians(lat0)),2),round(-(p['lat']-lat0)*K,2)]
classes={'primary':(3.35,4,60),'primary_link':(3.30,1,60),'secondary':(3.35,2,60),'tertiary':(3.15,2,60),'unclassified':(3.05,2,60),'residential':(2.85,2,60),'living_street':(2.75,2,20),'service':(2.65,1,60)}
def numeric(v,default):
 try:return float(str(v).split(';')[0].replace('m','').strip())
 except:return default
roads=[]; buildings=[]; nodes={}; links=collections.defaultdict(list); edge_count=collections.Counter(); intersections=[]; graph=collections.defaultdict(list); signs=[]; lots=[]; bus=[]
for e in raw['elements']:
 t=e.get('tags',{}); cls=t.get('highway'); typ=e['type']; id=e['id']; geom=e.get('geometry',[])
 if typ=='node':
  if cls in ['traffic_signals','crossing','give_way','stop','bus_stop'] or t.get('traffic_sign'): signs.append(dict(id=id,p=xy(e),kind=cls or 'sign',tags=t))
  continue
 if len(geom)<2:continue
 pts=list(map(xy,geom)); nd=e.get('nodes',[])
 if cls in classes and t.get('access') not in ('private','no') and t.get('motor_vehicle') != 'no' and t.get('service') not in ('driveway','parking_aisle','drive-through'):
  lw,n,lim=classes[cls]; ow=t.get('oneway') in ('yes','1','-1') or t.get('junction')=='roundabout';
  if t.get('oneway')=='-1':pts.reverse();nd=nd[::-1]
  if ow:n=1
  n=int(max(1,min(8,numeric(t.get('lanes'),n))))
  if not ow:n=max(n,2) if cls!='service' else n
  w=max(2.6,min(35,numeric(t.get('width'),lw*n + (0.25 if n>1 else 0))))
  l=round(numeric(t.get('maxspeed'),lim)); l=max(5,min(110,l));
  rd=dict(id=id,name=t.get('name',''),kind=cls,points=pts,nodes=nd,lanes=n,width=round(w,2),oneway=ow,speed=l,speed_source='OSM' if t.get('maxspeed') and str(t['maxspeed']).isdigit() else 'training_default',tags={k:v for k,v in t.items() if k in ['surface','junction','lanes','lanes:forward','lanes:backward','width','maxspeed','oneway','bridge','tunnel','layer']})
  if t.get('bridge')=='yes' or t.get('tunnel')=='yes':rd['grade_separated']=True
  roads.append(rd)
  for i,node in enumerate(nd):
   nodes[node]=pts[i]
   if i>0:
    a,b=nd[i-1:i+1]; length=math.dist(nodes[a],nodes[b]);
    if length<0.25:continue
    edge_count[a]+=1;edge_count[b]+=1
    graph[a].append((b,length,len(roads)-1));
    if not ow:graph[b].append((a,length,len(roads)-1));
  continue
 if t.get('building') and len(pts)>=4 and pts[0]==pts[-1]:
  h=numeric(t.get('height'),numeric(t.get('building:levels'),0)*3.1)
  if not h:h=5.0 if t.get('building') in ('house','detached','garage','garages','shed','yes') else 10.0
  buildings.append(dict(id=id,points=pts[:-1],height=round(max(2.5,min(h,55)),1),measured='height' in t or 'building:levels' in t,kind=t.get('building'),name=t.get('name','')))
 elif t.get('amenity')=='parking' and len(pts)>3 and pts[0]==pts[-1]:lots.append(dict(id=id,points=pts[:-1]))
# Main drivable roads include approach and full Fokinsky street grid. Choose nearest segment on Moscow lane or nearest actual road.
# Build graph strongly connected subset for traffic, skip grade-separated paths.
def nearest(point, filt=lambda r:True):
 best=None
 for i,r in enumerate(roads):
  if not filt(r):continue
  for j,(a,b) in enumerate(zip(r['points'],r['points'][1:])):
   dx=b[0]-a[0];dy=b[1]-a[1]; norm=dx*dx+dy*dy
   if norm<1:continue
   q=max(.1,min(.9,((point[0]-a[0])*dx+(point[1]-a[1])*dy)/norm)); x=[a[0]+q*dx,a[1]+q*dy]; d=math.dist(x,point)
   if best is None or d<best[0]:best=(d,i,j,x,[dx/math.sqrt(norm),dy/math.sqrt(norm)])
 return best
start=nearest([0,0],lambda r:r['name']=='Московский проезд') or nearest([0,0],lambda r:r['kind'] not in ('service',))
_,rid,seg,p,d=start;r=roads[rid]; off=r['width']/4 if not r['oneway'] else 0
# world X east / Z south => driver's right perp (-dz,dx) when moving forward
spawn=dict(p=[round(p[0]-d[1]*off,3),round(p[1]+d[0]*off,3)],heading=d,road_id=r['id'],road_name=r['name'])
for n,k in edge_count.items():
 if k>=3:intersections.append(dict(p=nodes[n],degree=k,id=n))
for s in signs:
 v=nearest(s['p']);
 if v and v[0]<14:
  _,i,j,p,d=v;s['road_id']=roads[i]['id'];s['road_p']=p;s['heading']=d;s['width']=roads[i]['width'];s['synthetic_geometry']=True
# OSM-linked graph walks, no invented street centerlines. Each is a finite route; runtime respawns only off-screen.
random.seed(1238); candidates=[n for n,es in graph.items() if len(es)>=2 and math.dist(nodes[n],[0,0])<2500]
paths=[]
near_candidates=[n for n in candidates if math.dist(nodes[n],spawn["p"])<850]
for z in range(120):
 if not candidates:break
 n=random.choice(near_candidates if z<60 and near_candidates else candidates); p=[nodes[n]]; ids=[]; visited={n}; prev=None; distance=0
 for j in range(100):
  opts=[e for e in graph[n] if e[0]!=prev and e[0] not in visited and roads[e[2]]['kind']!='service' and not roads[e[2]].get('grade_separated')]
  if not opts:break
  v,le,ri=random.choice(opts); p.append(nodes[v]);ids.append(ri);distance+=le;prev,n=n,v;visited.add(n)
  if distance>850:break
 if distance<160 or len(p)<4:continue
 lane=[]
 for i,q in enumerate(p):
  a=p[max(0,i-1)];b=p[min(len(p)-1,i+1)];dx=b[0]-a[0];dy=b[1]-a[1];n=math.hypot(dx,dy)
  r=roads[ids[min(i,len(ids)-1)]];off=(r['width']/2-r['width']/max(r['lanes'],1)/2)
  lane.append([round(q[0]-dy/n*off,2),round(q[1]+dx/n*off,2)] if n else q)
 paths.append(dict(points=lane,length=round(distance,1),spawn_distance=round(math.dist(lane[0],spawn["p"]),1)))
paths.sort(key=lambda t:t["spawn_distance"])
# targets for practice; actual signal and pedestrian crossing positions. No specific official exam sequence.
targets=[dict(kind='start',p=spawn['p'],name=spawn['road_name'],source='OSM road + synthetic spawn')]
for s in signs:
 if s.get('road_id') and s['kind'] in ('traffic_signals','crossing','give_way') and math.dist(s['p'],[0,0])<2000:targets.append(dict(kind=s['kind'],p=s['p'],name=s['kind'],source='OSM',road_id=s['road_id']))
out=dict(source='OpenStreetMap contributors',license='ODbL-1.0',source_url='https://www.openstreetmap.org/copyright',download='2026-12-25',osm_timestamp=raw.get('osm3s',{}).get('timestamp_osm_base'),origin=[lat0,lon0],bounds=[53.204,34.399,53.235,34.454],roads=roads,buildings=buildings,parking=lots,events=signs,intersections=intersections,spawn=spawn,npc_paths=paths,exam_targets=targets,notes=['Road/building outlines from OSM; road width/lanes and building height estimates where OSM lacks tags.','Traffic phasing, line markings and sign appearance approximate; no surveyed road profile.','Former MREO location; no claim this is the current official exam route.'])
(P/'data/bryansk_map.json').write_text(json.dumps(out,ensure_ascii=False,separators=(',',':')),encoding='utf8')
print('roads',len(roads),'buildings',len(buildings),'signs',len(signs),'intersections',len(intersections),'paths',len(paths),'targets',len(targets),'spawn',spawn)


