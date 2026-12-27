"""Native ambientCG 4K extraction of only required cabin PBR maps. CC0.
No source upscaling. Calibrate color and linear roughness to the existing RC4 material.
Run from project root, network required. ZIP members CRC-verified by zipfile.
"""
import io, urllib.request, re, zipfile, time, hashlib, json
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor, as_completed
from PIL import Image
import numpy as np
ROOT=Path("assets/textures_high/vehicle_interior")
LOW=Path("assets/textures/vehicle_interior")
SETS={"plastic":"Plastic012B","leather":"Leather026","fabric":"Fabric063","rubber":"Rubber004","headliner":"Fabric001"}
ROOT.mkdir(parents=True,exist_ok=True)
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
def sha(b):return hashlib.sha256(b).hexdigest()
def process(item):
    key,asset=item
    url=f"https://ambientcg.com/get?file={asset}_4K-JPG.zip"
    remote=RemoteZip(url)
    rows=[]
    with zipfile.ZipFile(remote) as z:
        for name,kind in [("Color","color"),("Roughness","roughness"),("NormalGL","normalgl")]:
            member=next(x for x in z.namelist() if x.endswith(f"_{name}.jpg"))
            original=z.read(member); source=Image.open(io.BytesIO(original));source.load()
            if max(source.size)!=4096:raise ValueError((member,source.size))
            outfile=ROOT/f"{key}_{kind}.jpg"
            if kind=="normalgl":
                # Source true OpenGL normal data, re-encode high quality with no chroma subsampling.
                result=source.convert("RGB")
                result.save(outfile,quality=92,subsampling=0,optimize=True)
            else:
                x=np.array(source.convert("L"),dtype=np.float32)
                y=np.array(Image.open(LOW/outfile.name).convert("L"),dtype=np.float32)
                # Same-source lower-resolution maps were calibrated to charcoal and matte.
                # Preserve native 4K detail while matching old mean and contrast.
                # Estimate calibration against native downsample to distinguish actual native variations.
                low_src=np.array(source.convert("L").resize((y.shape[1],y.shape[0]),Image.Resampling.LANCZOS),dtype=np.float32)
                sd=float(low_src.std()); scale=float(y.std())/max(sd,.01)
                if kind=="roughness":
                    xx=np.clip((x-float(low_src.mean()))*scale+float(y.mean()),0.65*255,255)
                else:
                    xx=np.clip((x-float(low_src.mean()))*scale+float(y.mean()),0,255)
                result=Image.fromarray(np.rint(xx).astype(np.uint8))
                result.save(outfile,quality=92 if kind=="color" else 90,optimize=True)
            check=Image.open(outfile);check.load()
            rows.append({"asset":asset,"source":url,"archive_member":member,"native_dimensions":list(source.size),"source_sha256":sha(original),"output":outfile.name,"output_sha256":sha(outfile.read_bytes()),"output_bytes":outfile.stat().st_size,"transform":"OpenGL normal RGB; high quality JPEG, no chroma subsampling" if kind=="normalgl" else "Native grayscale, lower-tier matched mean and standard deviation; roughness clamped to existing matte interval; JPEG"})
            print("DONE",key,kind,source.size,outfile.stat().st_size,flush=True)
    return rows
manifest=[]
with ThreadPoolExecutor(max_workers=3) as pool:
    jobs={pool.submit(process,item):item for item in SETS.items()}
    for f in as_completed(jobs):
        try:manifest.extend(f.result())
        except Exception as e:print("FAILED",jobs[f],repr(e),flush=True)
        (ROOT/"manifest.json").write_text(json.dumps(sorted(manifest,key=lambda x:x["output"]),indent=2),encoding="utf-8")
if len(manifest)!=15:raise SystemExit(f"Only {len(manifest)}/15 verified maps")
print("ALL",len(manifest),sum(r["output_bytes"] for r in manifest),flush=True)
