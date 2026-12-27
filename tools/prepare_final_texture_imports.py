"""Prepare Godot GPU-compressed 4K/8K imports from native-size source assets.
Preserve PBR data conventions from the matching original .import; only dimensions change.
Run from project root AFTER asset generation/download, before Godot --editor --import.
"""
from pathlib import Path
from hashlib import md5,sha256
import re,json
from PIL import Image
ROOT=Path.cwd(); rows=[]
for quality,threshold in [('high',4096),('ultra',8192)]:
 root=ROOT/'assets'/f'textures_{quality}'
 if not root.exists():continue
 for path in sorted(root.rglob('*')):
  if path.suffix.lower() not in {'.png','.jpg','.jpeg','.webp'}:continue
  rel=path.relative_to(root); base=ROOT/'assets'/'textures'/rel
  assert base.is_file(),f'No matching baseline texture/path {rel}'
  with Image.open(path) as im: dims=im.size; mode=im.mode
  assert max(dims)>=threshold,f'Not native target-size {rel}: {dims}'
  original=Path(str(base)+'.import'); assert original.exists(),f'No matching import {rel}'
  params=original.read_text('utf-8-sig').split('[params]',1)[1].strip()
  normal='normal' in path.name.lower()
  for key,val in {'compress/mode':'2','compress/high_quality':'false','compress/normal_map':'1' if normal else '2','mipmaps/generate':'true','mipmaps/limit':'-1','process/size_limit':'0','process/normal_map_invert_y':'false','detect_3d/compress_to':'1'}.items():
   if re.search(rf'(?m)^{re.escape(key)}=',params):params=re.sub(rf'(?m)^{re.escape(key)}=.*$',f'{key}={val}',params)
   else:params+=f'\n{key}={val}'
  res='res://'+path.relative_to(ROOT).as_posix(); digest=md5(res.encode()).hexdigest(); imported='res://.godot/imported/'+path.name+'-'+digest+'.s3tc.ctex'
  ip=Path(str(path)+'.import'); uid=''
  if ip.exists():
   m=re.search(r'(?m)^uid="[^"\n]+"',ip.read_text('utf-8-sig')); uid=m.group(0)+'\n' if m else ''
  ip.write_text(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n{uid}path.s3tc="{imported}"\nmetadata={{\n"imported_formats": ["s3tc_bptc"],\n"vram_texture": true\n}}\n\n[deps]\n\nsource_file="{res}"\ndest_files=["{imported}"]\n\n[params]\n\n{params}\n',encoding='utf-8')
  rows.append({'quality':quality,'relative':str(rel).replace('\\','/'),'pixels':list(dims),'mode':mode,'normal':normal,'bytes':path.stat().st_size,'sha256':sha256(path.read_bytes()).hexdigest()})
Path('tests/hires').mkdir(parents=True,exist_ok=True)
Path('tests/hires/inventory.json').write_text(json.dumps(rows,indent=2),encoding='utf-8')
print('native-size maps',len(rows),'source MiB',round(sum(x['bytes'] for x in rows)/1048576,1))
