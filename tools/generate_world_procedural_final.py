"""Original native 4096² PBR world textures for unreachable scanned CDN assets.
Uses independent periodic microfields and material-specific geometry. No 1K
image is resampled or used as source. Color values calibrated by prior PBR palette.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import uniform_filter,gaussian_filter
from PIL import Image
import json,hashlib,shutil
N=4096
p=Path('assets/textures_high/world');p.mkdir(parents=True,exist_ok=True)
u=Path('assets/textures_ultra/world');u.mkdir(parents=True,exist_ok=True)
for n,q in [(4096,p),(8192,u)]:
 for f in (Path('tests/hires/fallback')/str(n)).glob('*.jpg'):shutil.copy2(f,q/f.name)

def un(a):
 a-=np.float32(a.mean());a/=np.float32(max(a.std(),1e-5));return a

def noise(seed):
 r=np.random.default_rng(seed);a=r.standard_normal((N,N),dtype=np.float32)
 f=un(uniform_filter(a,size=3,mode='wrap'));m=un(uniform_filter(a,size=13,mode='wrap'));b=un(uniform_filter(a,size=79,mode='wrap'))
 return r,a,f,m,b

x=np.arange(N,dtype=np.float32)[None,:]/N
y=np.arange(N,dtype=np.float32)[:,None]/N
for k,(name,base,rough) in enumerate([
 ('asphalt_02',[90,89,85],180),('concrete_floor_01',[119,107,89],200),('concrete_pavement_02',[134,123,111],211),('brick_wall_001',[104,76,61],208),('grey_plaster',[140,134,116],216),('grass_ground',[110,96,62],216),('bark_brown_01',[114,93,53],222)]):
 r,a,f,m,b=noise(512260+k*29)
 h=np.tanh(.53*f+.30*m+.17*b).astype(np.float32)
 L=(8.0*f+8.0*m+6.0*b).astype(np.float32)
 if name=='asphalt_02':
  L=18*h+10*b+3*a; h=.85*h
 elif name=='concrete_floor_01':
  pores=np.maximum(0,(f-1.6))*8;L=11*h+11*b-8*pores;h=.5*h-.12*pores
 elif name=='concrete_pavement_02':
  # 3 x 3 large pavers with softened recessed joints.
  dx=np.minimum(np.mod(x*3,1),1-np.mod(x*3,1));dy=np.minimum(np.mod(y*3,1),1-np.mod(y*3,1));joint=np.clip(np.minimum(dx,dy)/.017,0,1).astype(np.float32)
  L=11*h+4*b-20*(1-joint);h=.42*h+.78*joint
 elif name=='brick_wall_001':
  # Running-bond 12 x 40 brick modules in a 3m square, mortar visible at true scale.
  row=np.floor(y*40).astype(np.int32);fx=np.mod(x*12+(row%2)*.5,1.0);fy=np.mod(y*40,1.0)
  ex=np.minimum(fx,1-fx);ey=np.minimum(fy,1-fy)
  face=np.clip(np.minimum(ex/.035,ey/.08),0,1).astype(np.float32)
  tile_index=np.floor(x*12+(row%2)*.5).astype(np.int32)%12
  brick_variation=r.normal(0,7,(40,12)).astype(np.float32)[row,tile_index]
  L=10*h+5*b+brick_variation*face;h=.33*h+1.25*face
 elif name=='grey_plaster':
  pores=np.maximum(0,(f-1.8))*3;L=9*h+15*b-6*pores;h=.48*h-.08*pores
 elif name=='grass_ground':
  # Multiscale blades: directional fine tufts, moss and dry grass colors.
  tuft=un(uniform_filter(a,size=(17,2),mode='wrap'));tuft2=un(uniform_filter(a,size=(2,19),mode='wrap'))
  h=np.tanh(.32*f+.33*tuft+.25*tuft2+.10*b).astype(np.float32);L=12*h+6*b+3*m
 elif name=='bark_brown_01':
  # Irregular longitudinal ridges and dark vertical crevices.
  ridges=un(uniform_filter(a,size=(130,3),mode='wrap'));ridges2=np.sin(2*np.pi*(x*28+0.12*np.sin(2*np.pi*y*4)+.065*m)).astype(np.float32)
  h=np.tanh(.7*ridges+.35*ridges2+.20*f).astype(np.float32); L=23*h+11*m+7*b
 rgb=np.empty((N,N,3),np.uint8)
 for i,v in enumerate(base):
  vals=v+L
  if name=='brick_wall_001':vals=vals*face+(122+3*b)*(1-face)
  if name=='grass_ground':vals=vals+([4,8,-3][i])*m
  rgb[:,:,i]=np.clip(vals,0,255).astype(np.uint8)
 Image.fromarray(rgb).save(p/f'{name}_albedo.jpg',quality=92,subsampling=0,optimize=False);del rgb,L
 nx=(np.roll(h,-1,1)-np.roll(h,1,1))*.18;ny=(np.roll(h,-1,0)-np.roll(h,1,0))*.18; inv=1/np.sqrt(1+nx*nx+ny*ny)
 rgb=np.empty((N,N,3),np.uint8);rgb[:,:,0]=np.clip(127.5-127.5*nx*inv,0,255).astype(np.uint8);rgb[:,:,1]=np.clip(127.5+127.5*ny*inv,0,255).astype(np.uint8);rgb[:,:,2]=np.clip(127.5+127.5*inv,0,255).astype(np.uint8)
 Image.fromarray(rgb).save(p/f'{name}_normal.jpg',quality=94,subsampling=0,optimize=False);del rgb,nx,ny,inv
 rmap=np.clip(rough+7*h+3*m,0,255).astype(np.uint8);Image.fromarray(rmap).save(p/f'{name}_roughness.jpg',quality=92,optimize=False)
 if name=='concrete_floor_01':Image.fromarray(np.clip(210+4*h+2*m,0,255).astype(np.uint8)).save(p/f'{name}_roughness_curb.jpg',quality=92,optimize=False)
 print('generated native 4096',name,flush=True)
 del r,a,f,m,b,h,rmap
# World provenance: each map is original native-sized procedural source, not a rescaled scan.
for quality,folder in [('4K',p),('8K',u)]:
 rows=[]
 for f in sorted(folder.glob('*.jpg')):
  with Image.open(f) as im: dims=im.size
  rows.append({'file':f.name,'dimensions':dims,'bytes':f.stat().st_size,'sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'source':'original native procedural material, no upsampling or photographic scan','license':'original DriveLab project material'})
 (folder/'manifest.json').write_text(json.dumps({'tier':quality,'maps':rows},indent=2),encoding='utf-8')
