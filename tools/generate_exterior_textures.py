"""Deterministic original DriveLab micro-materials. No external images except CC0 ambientCG Rubber001 detail."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageFilter,ImageDraw,ImageFont
P=Path(__file__).resolve().parents[1]/'assets/textures/vehicle_exterior'
P.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(20261225)
N=1024

def grey(arr,path):
 Image.fromarray(np.uint8(np.clip(arr,0,1)*255),'L').convert('RGB').save(P/path,optimize=True)
def rgb(arr,path):
 Image.fromarray(np.uint8(np.clip(arr,0,1)*255),'RGB').save(P/path,optimize=True)
def blurred_noise(n,sigma):
 a=Image.fromarray(np.uint8(rng.random((n,n))*255),'L').resize((N,N),Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(sigma))
 return np.asarray(a,dtype=np.float32)/255.-.5

def normal(h,path,strength):
 # GL normal map: image row axis points down, tangent Y is up.
 dx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*strength
 dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*strength
 norm=np.stack((-dx,dy,np.ones(h.shape,dtype=np.float32)),axis=2)
 norm/=np.linalg.norm(norm,axis=2,keepdims=True)
 rgb(norm*.5+.5,path)

# Metallic paint: a restrained fine flake distribution and small orange-peel
# roughness; the tint is supplied by the material, not copied from a car photo.
noise=blurred_noise(64,2.7)
fine=(rng.random((N,N))-.5)
flake=(rng.random((N,N))>0.987).astype(np.float32)
color=.969+noise*.018+fine*.018+flake*.022
rough=.285+noise*.045+fine*.015-flake*.045
height=noise*.17+fine*.075+flake*.09
grey(color,'PaintFlake_Color.png');grey(rough,'PaintFlake_Roughness.png');normal(height,'PaintFlake_NormalGL.png',1.8)

# Swept headlamp polymer optics: shallow, almost invisible fine fluting.
# Retain a neutral RGB/albedo to avoid changing signal colors.
y,x=np.mgrid[0:N,0:N].astype(np.float32)
optic_h=np.sin(x*2*np.pi/58)*.07+np.sin(y*2*np.pi/132)*.035+blurred_noise(64,2)*.018
optic_c=.97+optic_h*.15
optic_r=.36+optic_h*.18
grey(optic_c,'Optic_Color.png');grey(optic_r,'Optic_Roughness.png');normal(optic_h,'Optic_NormalGL.png',3.)

# Original non-branded road tyre texture. U = circumference (1.81m), V =
# profile from inner sidewall across tread to outer sidewall; the UV mapping
# in tire_mesh follows this profile. Width is the original 175mm model.
X=x/N;Y=y/N
sample=Image.open(P/'Rubber001_1K-JPG_Color.jpg').convert('L')
sample=np.asarray(sample,dtype=np.float32)/255.
sample-=sample.mean()
# Rubber001 is a granulated rubber material, not a tyre tread scan. Its modified,
# subtle desaturated microdetail gives the underlying rubber slight grain only.
base=.135+sample*.14+blurred_noise(30,3)*.035
height=np.zeros_like(base)+sample*.07
rough=np.full_like(base,.80)+sample*.10
# Four continuous circumferential grooves plus staggered herringbone sipes.
road=(Y>.34)&(Y<.66)
base=np.where(road,base+.009,base)
rough=np.where(road,rough+.07,rough)
groove=np.zeros_like(base)
for v,wide in [(.409,.006),(.473,.005),(.529,.005),(.594,.006)]:
 dist=np.abs(Y-v)
 groove=np.maximum(groove,np.clip(1.-dist/wide,0,1))
# Main transverse tread blocks: slightly angled, opposite handed either side.
for left,right,tilt,phase in [(.34,.409,3.8,.0),(.409,.473,-2.5,.4),(.473,.529,1.4,.15),(.529,.594,2.5,.65),(.594,.66,-3.8,.25)]:
 within=(Y>=left)&(Y<=right)
 t=(X*38+(Y-left)*tilt+phase)%1.
 v=np.minimum(t,1-t)
 transverse=np.clip(1-v/.10,0,1)*within
 groove=np.maximum(groove,transverse*.85)
 # Fine tread sipes inside each block, visually weaker than main grooves.
 t2=(X*76+(Y-left)*tilt*1.25+.32)%1.
 sipe=np.clip(1-np.minimum(t2,1-t2)/.035,0,1)*within*.32
 groove=np.maximum(groove,sipe)
base-=groove*.052;height-=groove*.34;rough+=groove*.055
# Fine raised mould lines and restrained sidewall bands.
for v in [.085,.097,.305,.318,.683,.696,.903,.915]:
 ring=np.clip(1-np.abs(Y-v)/.0025,0,1)
 height+=ring*.055;base+=ring*.009
# Sidewall embossing: dimensions and generic construction text only, not a
# fabricated tire-maker logo. Write once around each side of the tyre UV.
font_path=Path('C:/Windows/Fonts/arialbd.ttf');font=ImageFont.truetype(str(font_path),24) if font_path.exists() else ImageFont.load_default()
mask=Image.new('L',(N,N));draw=ImageDraw.Draw(mask)
for y0 in [167,790]:
 draw.text((100,y0),'175/65 R14 82H',font=font,fill=180)
 draw.text((590,y0),'RADIAL TUBELESS',font=font,fill=160)
emb=np.asarray(mask,dtype=np.float32)/255.
base+=emb*.035;height+=emb*.11;rough-=emb*.07
base=np.clip(base,.055,.22)
color=np.stack((base*.98,base,base*1.025),axis=2)
rgb(color,'TireRoad_Color.png');grey(rough,'TireRoad_Roughness.png');normal(height,'TireRoad_NormalGL.png',2.4)
print('Generated original map set',len(list(P.glob('*.png'))))
