"""Native ambientCG fallback world map pack; only compressed ZIP members fetched.
Original role-compatible scan replacements, not the same Poly Haven scans.
No resizing/upscaling; CRC and SHA256 provenance.
"""
import io,urllib.request,re,zipfile,time,hashlib,json
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor,as_completed
from PIL import Image,ImageStat
import numpy as np
ROOT=Path("assets")
class RemoteZip(io.RawIOBase):
    def __init__(self,url):
        self.url=url; self.pos=0; self.size=0; self.cache={}
        req=urllib.request.Request(url,headers={"Range":"bytes=-65536","User-Agent":"Mozilla/5.0"})
        with urllib.request.urlopen(req,timeout=60) as response:
            m=re.fullmatch(r"bytes (\d+)-(\d+)/(\d+)",response.headers.get("Content-Range",""))
            if response.status != 206 or not m: raise RuntimeError("Source does not support verified byte ranges")
            self.url=response.url
            self.size=int(m.group(3)); self.cache[int(m.group(1))]=response.read()
    def readable(self):return True
    def seekable(self):return True
    def tell(self):return self.pos
    def seek(self,offset,whence=0):
        self.pos=offset if whence==0 else self.pos+offset if whence==1 else self.size+offset
        if self.pos<0:raise OSError("negative offset")
        return self.pos
    def read(self,n=-1):
        if n<0:n=self.size-self.pos
        n=min(n,self.size-self.pos)
        if n<=0:return b""
        start,end=self.pos,self.pos+n-1
        for offset,buf in self.cache.items():
            if offset<=start and end<offset+len(buf):
                self.pos+=n;return buf[start-offset:start-offset+n]
        for trial in range(4):
            try:
                rq=urllib.request.Request(self.url,headers={"Range":f"bytes={start}-{end}","User-Agent":"Mozilla/5.0"})
                with urllib.request.urlopen(rq,timeout=100) as response:
                    expected=f"bytes {start}-{end}/{self.size}"
                    if response.status!=206 or response.headers.get("Content-Range")!=expected:
                        raise IOError("range mismatch: "+str(response.headers.get("Content-Range"))+" expected "+expected)
                    content=response.read()
                if len(content)!=n:raise IOError("length mismatch")
                if n<100000:self.cache[start]=content
                self.pos+=n
                return content
            except Exception:
                if trial==3:raise
                time.sleep(2**trial)

roles={"Color":"albedo","NormalGL":"normal","Roughness":"roughness"}
jobs=[
 ("textures_high","clean_asphalt","Asphalt025A","4K",list(roles)),
 ("textures_ultra","clean_asphalt","Asphalt025A","8K",["Color"]),
 ("textures_high","concrete_floor_01","Concrete047A","4K",list(roles)),
 ("textures_high","concrete_pavement_02","PavingStones152","4K",list(roles)),
 ("textures_high","grass_ground","Grass004","4K",list(roles)),
 ("textures_high","brick_wall_001","Bricks059","4K",list(roles)),
 ("textures_high","grey_plaster","Plaster001","4K",list(roles)),
 ("textures_high","bark_brown_01","Bark003","4K",list(roles)),
 ("textures_high","asphalt_02","Asphalt002","4K",list(roles)),
]
def sha(b):return hashlib.sha256(b).hexdigest()
def process(job):
 tier,key,asset,res,maps=job
 url=f"https://ambientcg.com/get?file={asset}_{res}-JPG.zip"
 remote=RemoteZip(url)
 rows=[]
 out=ROOT/tier/"world";out.mkdir(parents=True,exist_ok=True)
 with zipfile.ZipFile(remote) as z:
  for name in maps:
   member=next(x for x in z.namelist() if x.endswith(f"_{name}.jpg"))
   original=z.read(member); source=Image.open(io.BytesIO(original));source.load()
   if max(source.size)!=int(res[0])*1024:raise ValueError((member,source.size))
   outfile=out/f"{key}_{roles[name]}.jpg"
   result=source.convert("L" if name=="Roughness" else "RGB")
   if name=="Color":
    # Match preceding project's per-channel mean approximately without changing
    # native resolution; avoids darkening or washing out the training scene.
    old=Image.open(ROOT/"textures"/"world"/outfile.name).convert("RGB")
    oldmu=ImageStat.Stat(old).mean;newmu=ImageStat.Stat(result).mean
    channels=result.split()
    result=Image.merge("RGB",[chan.point([min(255,max(0,round(v+(oldmu[i]-newmu[i])*.70))) for v in range(256)]) for i,chan in enumerate(channels)])
   result.save(outfile,quality=94 if name=="NormalGL" else 92,subsampling=0,optimize=False)
   rows.append({"asset_id":asset,"page":"https://ambientcg.com/view?id="+asset,"archive":url,"archive_member":member,"role":roles[name],"native_dimensions":list(source.size),"source_sha256":sha(original),"file":outfile.name,"sha256":sha(outfile.read_bytes()),"bytes":outfile.stat().st_size,"license":"CC0 1.0","transformation":"Native same-size JPEG; original replacement scan, albedo approximately matched to previous color mean" if name=="Color" else "Native same-size JPEG"})
   print("DONE",tier,key,name,source.size,outfile.stat().st_size,flush=True)
   save_record(tier,rows[-1])
 return rows
import threading
lock=threading.Lock()
def save_record(tier,row):
 with lock:
  p=ROOT/tier/"world"/"manifest.json"
  d=json.loads(p.read_text()) if p.is_file() else {"provider":"ambientCG","license":"CC0 1.0","license_url":"https://docs.ambientcg.com/license/","assets":[]}
  d["assets"]=[x for x in d["assets"] if x["file"]!=row["file"]]+[row]
  p.write_text(json.dumps(d,indent=2))
with ThreadPoolExecutor(max_workers=3) as pool:
 futures={pool.submit(process,j):j for j in jobs}
 for f in as_completed(futures):
  try:f.result()
  except Exception as e:print("ERROR",futures[f],repr(e),flush=True)
