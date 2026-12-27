from pathlib import Path
import hashlib,json
from PIL import Image
P=Path(__file__).resolve().parents[1]/'assets/textures_high/vehicle_exterior'
rows=[]
estimates=json.loads((P/'roughness-estimates.json').read_text()) if (P/'roughness-estimates.json').exists() else {}
if (P/'normal-conversions.json').exists(): estimates.update(json.loads((P/'normal-conversions.json').read_text()))
for x in sorted(P.glob('*')):
 if x.suffix.lower() not in ('.jpg','.png'):continue
 with Image.open(x) as im:
  assert im.size==(4096,4096),(x,im.size)
  mode=im.mode
 row={'file':x.name,'resolution':[4096,4096],'mode':mode,'bytes':x.stat().st_size,'sha256':hashlib.sha256(x.read_bytes()).hexdigest()}
 if x.name in estimates and row['sha256']==estimates[x.name]['sha256']:
  row.update(estimates[x.name]);row['license']='CC0 1.0; derived from original source https://docs.ambientcg.com/license/'
 elif '_1K-JPG_' in x.name:
  aid=x.name.split('_1K-JPG_')[0]
  row.update({'source':f'https://ambientcg.com/get?file={aid}_4K-JPG.zip','member':x.name.replace('_1K-JPG_','_4K-JPG_'),'license':'CC0 1.0; https://docs.ambientcg.com/license/'})
 elif x.name.startswith(('Plastic012A_','Rubber001_','Metal050A_')):
  aid=x.name.split('_')[0]
  row.update({'source':f'https://ambientcg.com/get?file={aid}_4K-JPG.zip','derivation':'native 4K roughness remap by tools/generate_exterior_4k.py','license':'CC0 1.0; https://docs.ambientcg.com/license/'})
 else:
  row.update({'source':'Original procedural 4K; tools/generate_exterior_4k.py','license':'DriveLab original'})
 rows.append(row)
(P/'native-4k-manifest.json').write_text(json.dumps(rows,indent=2))
print('verified native 4096 images:',len(rows),'source MB:',round(sum(r['bytes'] for r in rows)/1e6,1))
