"""Native 4096x4096 original microgeometry maps; no upscaling existing 1K maps."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter,ImageDraw,ImageFont
import gc
P=Path(__file__).resolve().parents[1]/'assets/textures_high/vehicle_exterior'
P.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(202612254)
N=4096
def grey(a,name):
 Image.fromarray(np.uint8(np.clip(a,0,1)*255),'L').save(P/name,compress_level=3)
def rgb(a,name):
 Image.fromarray(np.uint8(np.clip(a,0,1)*255),'RGB').save(P/name,compress_level=3)
def noise(n,sigma):
 # New low-frequency shape plus genuinely native fine detail in each map.
 a=Image.fromarray(np.uint8(rng.random((n,n),dtype=np.float32)*255),'L').resize((N,N),Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(sigma))
 return np.asarray(a,dtype=np.float32)/255.-.5
def normal(h,name,strength):
 dx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*strength
 dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*strength
 norm=np.sqrt(dx*dx+dy*dy+1.0)
 a=np.empty((N,N,3),dtype=np.uint8)
 a[:,:,0]=np.uint8(np.clip(.5-dx/norm*.5,0,1)*255)
 a[:,:,1]=np.uint8(np.clip(.5+dy/norm*.5,0,1)*255)
 a[:,:,2]=np.uint8(np.clip(.5+.5/norm,0,1)*255)
 Image.fromarray(a,'RGB').save(P/name,compress_level=3)
def paint():
 peel=noise(64,10.8);fine=rng.random((N,N),dtype=np.float32)-.5
 flakes=(rng.random((N,N),dtype=np.float32)>.987).astype(np.float32)
 # Native microflake pattern; restrained micro-height, calibrated RC5 mean.
 grey(.969+peel*.018+fine*.018+flakes*.022,'PaintFlake_Color.png')
 rough=.285+peel*.045+fine*.015-flakes*.045
 grey(.34+(rough-rough.mean())*.9,'PaintFlake_Roughness_RC5.png')
 # Gradient computed at full native grid; coarse orange-peel requires factor four.
 normal(peel*.68+fine*.075+flakes*.09,'PaintFlake_NormalGL.png',1.8)
def optic():
 x=np.arange(N,dtype=np.float32)[None,:];y=np.arange(N,dtype=np.float32)[:,None]
 h=np.sin(x*2*np.pi/232)*.07+np.sin(y*2*np.pi/528)*.035+noise(64,8)*.018
 h+=np.sin(x*2*np.pi/13)*.0018
 grey(.97+h*.15,'Optic_Color.png');grey(.36+h*.18,'Optic_Roughness.png')
 normal(h,'Optic_NormalGL.png',12)
def tire():
 X=np.arange(N,dtype=np.float32)[None,:]/N;Y=np.arange(N,dtype=np.float32)[:,None]/N
 # Entire tire rubber grain is original, generated on native 4K sampling grid.
 sample=noise(1024,1)+rng.random((N,N),dtype=np.float32)*.14-.07
 base=.135+sample*.14+noise(30,12)*.035
 height=sample*.07;rough=np.full((N,N),.80,dtype=np.float32)+sample*.1
 road=(Y>.34)&(Y<.66);base+=road*.009;rough+=road*.07
 groove=np.zeros((N,N),dtype=np.float32)
 for v,w in [(.409,.006),(.473,.005),(.529,.005),(.594,.006)]:
  np.maximum(groove,np.clip(1-np.abs(Y-v)/w,0,1),out=groove)
 for left,right,tilt,phase in [(.34,.409,3.8,.0),(.409,.473,-2.5,.4),(.473,.529,1.4,.15),(.529,.594,2.5,.65),(.594,.66,-3.8,.25)]:
  within=(Y>=left)&(Y<=right)
  t=(X*38+(Y-left)*tilt+phase)%1
  np.maximum(groove,np.clip(1-np.minimum(t,1-t)/.10,0,1)*within*.85,out=groove)
  t=(X*76+(Y-left)*tilt*1.25+.32)%1
  np.maximum(groove,np.clip(1-np.minimum(t,1-t)/.035,0,1)*within*.32,out=groove)
 base-=groove*.052;height-=groove*.34;rough+=groove*.055
 del groove
 for v in [.085,.097,.305,.318,.683,.696,.903,.915]:
  ring=np.clip(1-np.abs(Y-v)/.0025,0,1);height+=ring*.055;base+=ring*.009
 font=ImageFont.truetype('C:/Windows/Fonts/arialbd.ttf',96)
 mask=Image.new('L',(N,N));draw=ImageDraw.Draw(mask)
 for y in [668,3160]:
  draw.text((400,y),'175/65 R14 82H',font=font,fill=180)
  draw.text((2360,y),'RADIAL TUBELESS',font=font,fill=160)
 emb=np.asarray(mask,dtype=np.float32)/255.;base+=emb*.035;height+=emb*.11;rough-=emb*.07
 base=np.clip(base,.055,.22)
 Image.fromarray(np.uint8(np.clip(np.stack((base*.98,base,base*1.025),axis=2),0,1)*255),'RGB').quantize(colors=256,dither=Image.Dither.NONE).save(P/'TireRoad_Color.png',compress_level=7)
 grey(rough,'TireRoad_Roughness.png');normal(height,'TireRoad_NormalGL.png',9.6)
def calibration():
 for src,dst,target,contrast in [('Plastic012A_1K-JPG_Roughness.jpg','Plastic012A_MatteRoughness_RC5.png',.59,.70),('Rubber001_1K-JPG_Roughness.jpg','Rubber001_MatteRoughness_RC5.png',.78,.65),('Metal050A_1K-JPG_Roughness.jpg','Metal050A_SatinRoughness_RC5.png',.23,.9),('Metal050A_1K-JPG_Roughness.jpg','Metal050A_CoatedWheelRoughness_RC5.png',.41,.7)]:
  if not (P/src).exists():continue
  with Image.open(P/src) as im: assert im.size==(N,N);a=np.asarray(im.convert('L'),dtype=np.float32)/255.
  grey(np.clip(target+(a-float(a.mean()))*contrast,.05,.97),dst)
if __name__=='__main__':
 import sys
 for cmd in sys.argv[1:] or ['paint','optic','tire','calibration']:
  globals()[cmd]();gc.collect();print(cmd,'PASS',flush=True)
