"""Fallback native 4K roughness microvariation from actual 4K CC0 albedo;
not a measured OEM roughness or true ambientCG roughness source."""
from pathlib import Path
import numpy as np, json, hashlib
from PIL import Image,ImageFilter
P=Path(__file__).resolve().parents[1]/'assets/textures_high/vehicle_exterior'
rows={}
for aid,dst,target,contrast in [('Plastic012A','Plastic012A_MatteRoughness_RC5.png',.59,.18),('Rubber001','Rubber001_MatteRoughness_RC5.png',.78,.22),('Plastic006','Plastic006_1K-JPG_Roughness.jpg',.823,.16)]:
 src=P/f'{aid}_1K-JPG_Color.jpg';out=P/dst
 if not src.exists() or out.exists():continue
 with Image.open(src) as im:
  assert im.size==(4096,4096)
  a=np.asarray(im.convert('L'),dtype=np.float32)/255.
  # Native microtexture; no resized image, low-frequency illumination removed.
  avg=np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(12)),dtype=np.float32)/255.
 micro=a-avg
 rough=np.clip(target+(micro-micro.mean())*contrast,.05,.97)
 im=Image.fromarray(np.uint8(rough*255),'L')
 if out.suffix=='.jpg':im.save(out,quality=95,subsampling=0)
 else:im.save(out,compress_level=3)
 rows[dst]={'source':src.name,'source_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'derivation':'Estimated native 4K roughness microvariation from actual CC0 albedo, not original ambientCG roughness map; absolute mean follows RC5 calibration','target_mean':target,'sha256':hashlib.sha256(out.read_bytes()).hexdigest()}
 print(dst,round(float(rough.mean()),3))
(P/'roughness-estimates.json').write_text(json.dumps(rows,indent=2))
