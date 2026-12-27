"""Native Poly Haven resolution pack, verified original downloads; no upscaling."""
from pathlib import Path
import urllib.request,json,hashlib,concurrent.futures,os,time
from PIL import Image
root=Path(__file__).resolve().parents[1]
api=json.loads((root/"tests/geometry/polyhaven-high-api.json").read_text())
jobs=[]
roles={"Diffuse":"albedo","nor_gl":"normal","Rough":"roughness"}
for ident in api:
 for key,role in roles.items():jobs.append(("4k",ident,key,role))
# Selectively native 8K, not all world resources; avoid excessive GPU allocation.
for key,role in roles.items():jobs.append(("8k","clean_asphalt",key,role))
jobs.append(("8k","brick_wall_001","Diffuse","albedo"))
def fetch(job):
 res,id,key,role=job
 tier="textures_high" if res=="4k" else "textures_ultra"
 output=root/"assets"/tier/"world"
 output.mkdir(parents=True,exist_ok=True)
 meta=api[id][key][res]["jpg"]
 dest=output/f"{id}_{role}.jpg"
 src=root/"tests/geometry/polyhaven-native-sources"/res/id
 src.mkdir(parents=True,exist_ok=True)
 temp=src/f"{id}_{role}.jpg"
 record={"asset_id":id,"page":"https://polyhaven.com/a/"+id,"license":"CC0 1.0","role":role,"resolution":res,"url":meta["url"],"source_md5":meta["md5"],"source_bytes":meta["size"],"file":dest.name}
 if not temp.is_file() or temp.stat().st_size!=meta["size"]:
  for attempt in range(3):
   try:
    req=urllib.request.Request(meta["url"],headers={"User-Agent":"DriveLab/1.0 educational simulator"})
    with urllib.request.urlopen(req,timeout=60) as f,open(temp.with_suffix(".partial"),"wb") as w:
     while chunk:=f.read(262144):w.write(chunk)
    os.replace(temp.with_suffix(".partial"),temp);break
   except Exception as e:
    if attempt==2:raise
    time.sleep(2)
 assert hashlib.md5(temp.read_bytes()).hexdigest()==meta["md5"],str(temp)
 with Image.open(temp) as im:
  im.load()
  dim=im.size
  assert max(dim)==(4096 if res=="4k" else 8192),dim
  record["dimensions"]=dim
  # Native source pixels; re-encode JPEG quality high (no dimension change).
  if role=="roughness":im=im.convert("L")
  else:im=im.convert("RGB")
  im.save(dest,quality=94 if role=="normal" else 92,subsampling=0,optimize=False)
 record["sha256"]=hashlib.sha256(dest.read_bytes()).hexdigest()
 record["bytes"]=dest.stat().st_size
 print("DONE",res,id,role,record["dimensions"],round(record["bytes"]/1e6,2),flush=True)
 return tier,record
records={}
with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
 # Prioritize the main road, then 8K, then others.
 ordered=jobs[:3]+jobs[24:]+jobs[3:24]
 futures={pool.submit(fetch,j):j for j in ordered}
 for f in concurrent.futures.as_completed(futures):
  try:
   tier,r=f.result()
   records.setdefault(tier,[]).append(r)
   path=root/"assets"/tier/"world"/"manifest.json"
   path.write_text(json.dumps({"provider":"Poly Haven","license":"CC0 1.0","license_url":"https://polyhaven.com/license","assets":sorted(records[tier],key=lambda x:x["file"])},indent=2))
  except Exception as e:print("ERROR",futures[f],repr(e),flush=True)
print("COMPLETE",[(k,len(v),round(sum(x["bytes"] for x in v)/1e6,2)) for k,v in records.items()],flush=True)
