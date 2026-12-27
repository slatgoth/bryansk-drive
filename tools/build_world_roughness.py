"""RC5 material-specific roughness calibration from existing CC0 source maps.
No new photographs. Linear scalar remapping preserves source grain.
"""
from pathlib import Path
from PIL import Image
import numpy as np
import hashlib,json
root=Path(__file__).resolve().parents[1]/"assets"/"textures"/"world"
items=[("clean_asphalt","roughness_dry",0.47,0.53),("concrete_floor_01","roughness_curb",0.44,0.56)]
records=[]
for id,suffix,offset,gain in items:
    src=root/(id+"_roughness.jpg")
    a=np.asarray(Image.open(src).convert("L"),dtype=np.float32)/255
    v=np.round(np.clip(offset+gain*a,0,1)*255).astype(np.uint8)
    dst=root/(id+"_"+suffix+".jpg")
    Image.fromarray(v).save(dst,quality=97,optimize=True)
    data=dst.read_bytes()
    records.append(dict(source=src.name,file=dst.name,sha256=hashlib.sha256(data).hexdigest(),bytes=len(data),dimensions_px=[1024,1024],linear_formula=f"{offset}+{gain}*R",source_mean=float(a.mean()),result_mean=float(v.mean()/255),license="CC0 source, derived scalar calibration"))
    print(dst.name, round(float(a.mean()),3),round(float(v.mean()/255),3))
p=root/"manifest.json";d=json.loads(p.read_text(encoding="utf-8"));d["derived_roughness"]=records;p.write_text(json.dumps(d,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
