"""Original seamless asphalt material generated from independent native-resolution
random fields. A fallback if measured high-resolution scans are unavailable;
no pixels or resampling from the older 1K texture. Implements PBR microrelief.
"""
from pathlib import Path
import sys, numpy as np
from scipy.ndimage import uniform_filter
from PIL import Image

for size in [int(x) for x in sys.argv[1:]] or [4096,8192]:
 p=Path('tests/hires/fallback')/str(size);p.mkdir(parents=True,exist_ok=True)
 rng=np.random.default_rng(20261226+size)
 # Actual independent per-texel mineral aggregate at target resolution.
 noise=rng.standard_normal((size,size),dtype=np.float32)
 def unit(x):
  x-=np.float32(x.mean()); x/=np.float32(max(x.std(),.00001));return x
 fine=unit(uniform_filter(noise,size=max(2,size//2048+1),mode='wrap'))
 medium=unit(uniform_filter(noise,size=max(5,size//512+1),mode='wrap'))
 broad=unit(uniform_filter(noise,size=max(17,size//64+1),mode='wrap'))
 # Mineral grains and binder, irregular multiscale texture rather than a tiled upscale.
 height=np.float32(.65)*fine+np.float32(.28)*medium+np.float32(.07)*broad
 height=np.tanh(height*0.85).astype(np.float32)
 light=np.float32(68.5)+np.float32(9.8)*height+np.float32(1.7)*broad+np.float32(1.3)*noise
 rgb=np.empty((size,size,3),dtype=np.uint8)
 for i,offset in enumerate([0,1.3,1.8]):rgb[:,:,i]=np.clip(light+np.float32(offset),0,255).astype(np.uint8)
 Image.fromarray(rgb).save(p/'clean_asphalt_albedo.jpg',quality=93,subsampling=0,optimize=False)
 del light,rgb,broad
 # Tangent-space OpenGL normal from surface gradients; strength calibrated to
 # realistic coarse asphalt and scaled consistently across native pixel sizes.
 gx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*np.float32(.18*size/4096)
 gy=(np.roll(height,-1,axis=0)-np.roll(height,1,axis=0))*np.float32(.18*size/4096)
 inv=(1.0/np.sqrt(1.0+gx*gx+gy*gy)).astype(np.float32)
 rgb=np.empty((size,size,3),dtype=np.uint8)
 rgb[:,:,0]=np.clip(127.5-127.5*gx*inv,0,255).astype(np.uint8)
 rgb[:,:,1]=np.clip(127.5+127.5*gy*inv,0,255).astype(np.uint8)
 rgb[:,:,2]=np.clip(127.5+127.5*inv,0,255).astype(np.uint8)
 Image.fromarray(rgb).save(p/'clean_asphalt_normal.jpg',quality=95,subsampling=0,optimize=False);del rgb,gx,gy,inv
 r=np.clip(168+9*height+2*medium,0,255).astype(np.uint8)
 Image.fromarray(r).save(p/'clean_asphalt_roughness.jpg',quality=93,optimize=False);del r
 d=np.clip(209+5*height+1.5*medium,0,255).astype(np.uint8)
 Image.fromarray(d).save(p/'clean_asphalt_roughness_dry.jpg',quality=93,optimize=False)
 print('native procedural',size,'maps',len(list(p.glob('*.jpg'))),flush=True)
 del noise,fine,medium,height,d
