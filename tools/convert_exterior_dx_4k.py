"""Reproduce native 4K NormalDX -> NormalGL conversion from ambientCG source ZIP."""
from pathlib import Path
import zipfile,io,sys
import numpy as np
from PIL import Image
P=Path(__file__).resolve().parents[1]/'assets/textures_high/vehicle_exterior'
for archive in sys.argv[1:]:
 with zipfile.ZipFile(archive) as z:
  name=next(n for n in z.namelist() if n.endswith('_NormalDX.jpg'))
  raw=z.read(name)
 with Image.open(io.BytesIO(raw)) as im:
  assert im.size==(4096,4096);a=np.array(im.convert('RGB'))
 a[:,:,1]=255-a[:,:,1]
 out=P/Path(name).name.replace('_4K-JPG_','_1K-JPG_').replace('_NormalDX','_NormalGL')
 Image.fromarray(a,'RGB').save(out,quality=95,subsampling=0)
 print(out)
