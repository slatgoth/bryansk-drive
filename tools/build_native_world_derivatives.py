"""Native 4K/8K world calibrated derivatives and Godot import metadata."""
from pathlib import Path
from PIL import Image,ImageDraw
import json,hashlib,copy,re
import numpy as np
root=Path(__file__).resolve().parents[1]
# Use direct native-source maps; generate window edges at destination resolution.
class DrawScaled:
 def __init__(self,img,scale):self.d=ImageDraw.Draw(img);self.scale=scale
 def xy(self,xy):
  if isinstance(xy[0],(tuple,list)):return [self.xy(v) for v in xy]
  return tuple(int(round(v*self.scale)) for v in xy)
 def rectangle(self,xy,**args):return self.d.rectangle(self.xy(xy),**args)
 def line(self,xy,**args):
  args["width"]=int(args.get("width",1)*self.scale)
  return self.d.line(self.xy(xy),**args)
 def polygon(self,xy,**args):return self.d.polygon(self.xy(xy),**args)
def derive(tier):
 directory=root/"assets"/tier/"world"
 if not directory.is_dir():return
 manifest=directory/"manifest.json"
 if not manifest.exists():return
 records=json.loads(manifest.read_text())
 derivatives=[]
 def record(dest,sources,formula):
  with Image.open(dest) as im:dim=im.size
  derivatives.append({"file":dest.name,"sources":sources,"operation":formula,"sha256":hashlib.sha256(dest.read_bytes()).hexdigest(),"dimensions":dim,"bytes":dest.stat().st_size,"license":"CC0 source and original derived art"})
 for id,suffix,offset,gain in [("clean_asphalt","roughness_dry",.47,.53),("concrete_floor_01","roughness_curb",.44,.56)]:
  src=directory/f"{id}_roughness.jpg"
  if not src.exists():continue
  dst=directory/f"{id}_{suffix}.jpg"
  with Image.open(src) as im: im.convert("L").point([round((offset+gain*i/255)*255) for i in range(256)]).save(dst,quality=97)
  record(dst,[src.name],f"{offset}+{gain}*R")
 if tier=="textures_high":
  # Reuse the established original procedural facade code, but create the
  # substrate directly from native 4K files and all linework at 4K scale.
  original=(root/"tools/build_world_facades.py").read_text(encoding="utf-8-sig")
  start=original.index("def make("); end=original.index('if __name__',start)
  code=original[start:end]
  code=code.replace('src=np.asarray(a).astype(float)','src=np.asarray(a).astype(np.float32)')
  code=code.replace('ImageDraw.Draw(a)','DrawScaled(a,4)').replace('ImageDraw.Draw(normal)','DrawScaled(normal,4)').replace('ImageDraw.Draw(rough)','DrawScaled(rough,4)').replace('ImageDraw.Draw(reflect)','DrawScaled(reflect,4)')
  code=code.replace('(W,W)','(4096,4096)')
  code=code.replace('quality=94,subsampling=0,optimize=True','quality=92,subsampling=0,optimize=False')
  def tiled(base,role,m):
   src=Image.open(directory/f"{base}_{role}.jpg").convert("RGB")
   nx=max(1,round(3.2/m));ny=max(1,round(3.1/m))
   out=Image.new("RGB",(4096,4096))
   for y in range(ny):
    for x in range(nx):
     x0=round(x*4096/nx);x1=round((x+1)*4096/nx)
     y0=round(y*4096/ny);y1=round((y+1)*4096/ny)
     out.paste(src.resize((x1-x0,y1-y0),Image.Resampling.LANCZOS),(x0,y0))
   return out
  ns={"ROOT":directory,"W":1024,"tiled":tiled,"np":np,"Image":Image,"DrawScaled":DrawScaled}
  exec(code,ns)
  for name,base,metres,panel,brick in [("facade_plaster","grey_plaster",1.0,False,False),("facade_panel","grey_plaster",1.0,True,False),("facade_brick","brick_wall_001",3.0,False,True)]:
   if not all((directory/f"{base}_{role}.jpg").exists() for role in ["albedo","roughness","normal"]):continue
   ns["make"](name,base,metres,panel,brick)
   for role in ("albedo","normal","roughness"):
    record(directory/f"{name}_{role}.jpg",[f"{base}_{role}.jpg"],"4K native substrate, original procedural 4K window linework")
 records["derived"]=derivatives
 manifest.write_text(json.dumps(records,indent=2))
 print(tier,"derived",len(derivatives))
 # Generate .import settings matching old options but unique UID/path hash;
 # Godot import will rewrite generated metadata and assign identity.
 for file in directory.glob("*.jpg"):
  template=root/"assets/textures/world"/(file.name+".import")
  if not template.exists():continue
  text=template.read_text()
  old="res://assets/textures/world/"+file.name
  new=f"res://assets/{tier}/world/{file.name}"
  text=text.replace(old,new)
  text=re.sub(r'^uid=.*\n','',text,flags=re.M)
  # Correct Godot imported-path MD5 on source path, retain format s3tc.
  old_hash=hashlib.md5(old.encode()).hexdigest()
  new_hash=hashlib.md5(new.encode()).hexdigest()
  text=text.replace(old_hash,new_hash)
  text=text.replace("compress/high_quality=false","compress/high_quality=true")
  file.with_suffix(file.suffix+".import").write_text(text)
if __name__=="__main__":
 derive("textures_high");derive("textures_ultra")
