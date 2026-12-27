"""Build original window facade modules over locally stored Poly Haven CC0 materials.
Each module covers 3.2m along a wall × 3.1m floor height. No external facade photos.
"""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
import numpy as np
W=1024
ROOT=Path(__file__).resolve().parents[1]/"assets"/"textures"/"world"

def tiled(base,role,m):
    src=Image.open(ROOT/(base+"_"+role+".jpg")).convert("RGB")
    # Integer number of periodic tiles per module: no discontinuous partial
    # repeat at window-module seams. The small (3–7%) size adjustment keeps
    # the nominal scan scale while retaining seamless brick mortar.
    nx=max(1,round(3.2/m));ny=max(1,round(3.1/m))
    out=Image.new("RGB",(src.width*nx,src.height*ny))
    for y in range(ny):
        for x in range(nx):out.paste(src,(x*src.width,y*src.height))
    return out.resize((W,W),Image.Resampling.LANCZOS)

def make(name,base,metres,panel=False,brick=False):
    a=tiled(base,"albedo",metres)
    normal=tiled(base,"normal",metres)
    rough=tiled(base,"roughness",metres)
    src=np.asarray(a).astype(float)
    if brick:
        # Keep natural brick color; modest contrast and exposure adjustment.
        src=np.clip(src*1.22+12,0,255)
    else:
        lum=src.mean(axis=-1,keepdims=True)
        src=np.clip(np.repeat(lum,3,axis=-1)*0.63+118,0,255)
    a=Image.fromarray(src.astype("uint8"),"RGB")
    c=ImageDraw.Draw(a);n=ImageDraw.Draw(normal);r=ImageDraw.Draw(rough)
    # Groundward floor joint at UV y=0, modest stained seam, not a thick stripe.
    if panel:
        for i,col in enumerate((169,155,183,195)):
            c.line((0,i+12,W,i+12),fill=(col,col,col),width=2)
        n.line((0,13,W,13),fill=(128,145,250),width=4)
        n.line((0,18,W,18),fill=(128,111,250),width=4)
    # A recessed single opening, sill, trim, mullions and original glass gradient.
    xa,xb,ya,yb=(280,744,248,790) if panel else ((276,748,260,812) if brick else (294,730,250,800))
    shadow=(72,66,61) if brick else (99,103,103)
    c.rectangle((xa-18,ya-20,xb+18,yb+18),fill=shadow)
    n.rectangle((xa-18,ya-20,xb+18,yb+18),fill=(128,128,255));r.rectangle((xa-18,ya-20,xb+18,yb+18),fill=(195,195,195))
    # Frame masonry/paint and edge normals.
    frame=(178,169,150) if brick else (195,198,193)
    c.rectangle((xa,ya,xb,yb),fill=frame)
    n.rectangle((xa,ya,xb,yb),fill=(128,128,255));r.rectangle((xa,ya,xb,yb),fill=(139,139,139))
    c.line((xa,ya,xb,ya),fill=(223,225,222),width=8)
    c.line((xa,ya,xa,yb),fill=(219,222,218),width=8)
    c.line((xb,ya,xb,yb),fill=(113,119,120),width=8)
    c.line((xa,yb,xb,yb),fill=(113,116,112),width=8)
    n.line((xa,ya,xb,ya),fill=(128,93,250),width=7)
    n.line((xa,ya,xa,yb),fill=(164,128,250),width=7)
    n.line((xb,ya,xb,yb),fill=(91,128,250),width=7)
    n.line((xa,yb,xb,yb),fill=(128,165,250),width=7)
    # Textured but neutral reflected sky/room shading, not photograph.
    g=(xa+34,ya+33,xb-34,yb-33)
    for y in range(g[1],g[3]+1):
        v=(y-g[1])/max(1,g[3]-g[1])
        rr=int(47+42*v);gg=int(65+49*v);bb=int(79+53*v)
        c.line((g[0],y,g[2],y),fill=(rr,gg,bb))
    n.rectangle(g,fill=(128,128,255));r.rectangle(g,fill=(56,56,56))
    # Irregular broad reflections inside panes; subtle curtains on one edge.
    reflect=Image.new("RGBA",(W,W),(0,0,0,0));dr=ImageDraw.Draw(reflect)
    dr.polygon([(g[0]+30,g[1]),(g[0]+76,g[1]),(g[0]+190,g[3]),(g[0]+119,g[3])],fill=(196,219,229,35))
    dr.polygon([(g[2]-110,g[1]),(g[2]-76,g[1]),(g[2]-15,g[3]),(g[2]-45,g[3])],fill=(171,201,220,24))
    a=Image.alpha_composite(a.convert("RGBA"),reflect).convert("RGB");c=ImageDraw.Draw(a)
    for x in range(g[2]-75,g[2]-8,12):c.line((x,g[1]+24,x+9,g[3]-15),fill=(97,108,111),width=2)
    xm=(xa+xb)//2;ym=(ya+yb)//2
    for rect in [(xm-11,ya+22,xm+11,yb-22),(xa+22,ym-9,xb-22,ym+9)]:
        c.rectangle(rect,fill=(181,187,185));n.rectangle(rect,fill=(128,128,255));r.rectangle(rect,fill=(142,142,142))
    # Projecting sill and lintel suggested through color + normal detail only.
    c.rectangle((xa-16,ya-3,xb+16,ya+12),fill=(163,161,150))
    c.rectangle((xa-25,yb-4,xb+25,yb+18),fill=(215,216,208))
    c.line((xa-25,yb-4,xb+25,yb-4),fill=(113,121,121),width=6)
    n.rectangle((xa-25,yb-4,xb+25,yb+18),fill=(128,154,250));r.rectangle((xa-25,yb-4,xb+25,yb+18),fill=(166,166,166))
    for role,im in [("albedo",a),("normal",normal),("roughness",rough)]:
        im.save(ROOT/(name+"_"+role+".jpg"),quality=94,subsampling=0,optimize=True)
    print(name)

if __name__=="__main__":
    make("facade_plaster","grey_plaster",1.0)
    make("facade_panel","grey_plaster",1.0,panel=True)
    make("facade_brick","brick_wall_001",3.0,brick=True)
