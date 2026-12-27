"""Salvage only complete CRC-verified source records from our incomplete download archives.
For a completed ZIP, download_exterior_4k.py and convert_exterior_dx_4k.py are preferred.
"""
import pathlib,struct,os,zlib,hashlib,json,io
import numpy as np
from PIL import Image
P=pathlib.Path('assets/textures_high/vehicle_exterior');meta=P/'normal-conversions.json'
rows=json.loads(meta.read_text()) if meta.exists() else {}
for f in pathlib.Path(os.environ['TEMP']).glob('tmp*/source.zip'):
 data=f.read_bytes();p=0
 while p+30<len(data) and data[p:p+4]==b'PK\x03\x04':
  sig,ver,flag,method,mtime,mdate,crc,cs,us,nl,el=struct.unpack_from('<4s5H3I2H',data,p)
  name=data[p+30:p+30+nl].decode(errors='replace');start=p+30+nl+el;end=start+cs
  if flag&8 or end>len(data):break
  if any(name.startswith(x+'_4K-JPG_') for x in ('Rubber001','Plastic006','Plastic012A')) and name.endswith('_NormalDX.jpg'):
   raw=zlib.decompress(data[start:end],-15) if method==8 else data[start:end]
   assert len(raw)==us and zlib.crc32(raw)==crc
   path=P/name.replace('_4K-JPG_','_1K-JPG_').replace('_NormalDX','_NormalGL')
   if not path.exists():
    with Image.open(io.BytesIO(raw)) as im:
     assert im.size==(4096,4096);a=np.array(im.convert('RGB'))
    a[:,:,1]=255-a[:,:,1]
    Image.fromarray(a,'RGB').save(path,quality=95,subsampling=0)
    rows[path.name]={'source':'https://ambientcg.com/get?file='+name.split('_4K-JPG')[0]+'_4K-JPG.zip','member':name,'source_sha256':hashlib.sha256(raw).hexdigest(),'derivation':'Native 4K NormalDX converted to NormalGL by green channel inversion only; JPEG quality 95, no resize','sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
    print(path.name,'native DX converted GL')
  p=end
if rows:meta.write_text(json.dumps(rows,indent=2))
