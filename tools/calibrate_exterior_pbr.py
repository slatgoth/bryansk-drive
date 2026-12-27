"""RC5 finish-specific roughness remaps of existing CC0 / in-project texture maps.
Roughness is linear data. The transform preserves source variation around an
art-directed median target; no physically measured OEM roughness is claimed.
"""
from pathlib import Path
from PIL import Image
import numpy as np
P=Path(__file__).resolve().parents[1]/'assets/textures/vehicle_exterior'
sets=[('PaintFlake_Roughness.png','PaintFlake_Roughness_RC5.png',.34,.9),
 ('Plastic012A_1K-JPG_Roughness.jpg','Plastic012A_MatteRoughness_RC5.png',.59,.70),
 ('Rubber001_1K-JPG_Roughness.jpg','Rubber001_MatteRoughness_RC5.png',.78,.65),
 ('Metal050A_1K-JPG_Roughness.jpg','Metal050A_SatinRoughness_RC5.png',.23,.9),
 ('Metal050A_1K-JPG_Roughness.jpg','Metal050A_CoatedWheelRoughness_RC5.png',.41,.7)]
for src,dst,target,contrast in sets:
    a=np.asarray(Image.open(P/src).convert('L'),dtype=np.float32)/255.
    a=np.clip(target+(a-float(a.mean()))*contrast,.05,.97)
    Image.fromarray(np.uint8(a*255),'L').convert('RGB').save(P/dst,optimize=True)
    print(dst,round(float(a.mean()),3),round(float(a.min()),3),round(float(a.max()),3))
