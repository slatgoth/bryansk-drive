"""Derive missing optional 4K PBR detail from native 4K color, never upscale the lower tier.
Generated normal/roughness estimates are NOT measured source maps.
"""
from pathlib import Path
import hashlib,json
import numpy as np
from PIL import Image,ImageFilter
ROOT=Path("assets/textures_high/vehicle_interior")
LOW=Path("assets/textures/vehicle_interior")
sha=lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
manifest=json.loads((ROOT/"derived_manifest.json").read_text()) if (ROOT/"derived_manifest.json").exists() else []
for c in ROOT.glob("*_color.jpg"):
    key=c.stem.removesuffix("_color")
    image=Image.open(c).convert("L")
    if max(image.size)!=4096:continue
    for kind in ("roughness","normalgl"):
        out=ROOT/f"{key}_{kind}.jpg"
        if out.exists():continue
        low=Image.open(LOW/out.name)
        if kind=="roughness":
            # Matte surface estimate: darker fiber/pores are slightly rougher.
            a=np.asarray(image.filter(ImageFilter.GaussianBlur(1.0)),dtype=np.float32)
            y=np.asarray(low.convert("L"),dtype=np.float32)
            a=-a
            a=(a-float(a.mean()))*(float(y.std())/max(float(a.std()),.01))+float(y.mean())
            result=Image.fromarray(np.rint(np.clip(a,.65*255,255)).astype(np.uint8))
        else:
            # Fine detail height inferred from local luminance, smoothed before differentiation.
            # NormalGL positive-Y convention: image row increases opposite physical texture Y.
            h=np.asarray(image.filter(ImageFilter.GaussianBlur(1.0)),dtype=np.float32)
            h-=np.asarray(image.filter(ImageFilter.GaussianBlur(6.0)),dtype=np.float32)
            dy,dx=np.gradient(h)
            ref=np.asarray(low.convert("RGB"),dtype=np.float32)
            target=0.5*(float(ref[:,:,0].std())+float(ref[:,:,1].std()))/127.5
            rms=np.sqrt(0.5*(float((dx*dx).mean())+float((dy*dy).mean())))
            scale=min(0.55,max(0.01,target/max(rms,.001)))
            nx=np.clip(-dx*scale,-.65,.65)
            ny=np.clip(dy*scale,-.65,.65)
            norm=np.sqrt(1+nx*nx+ny*ny)
            nrgb=np.empty((*h.shape,3),dtype=np.uint8)
            nrgb[:,:,0]=np.rint((nx/norm*.5+.5)*255).astype(np.uint8)
            nrgb[:,:,1]=np.rint((ny/norm*.5+.5)*255).astype(np.uint8)
            nrgb[:,:,2]=np.rint((1/norm*.5+.5)*255).astype(np.uint8)
            result=Image.fromarray(nrgb)
        tmp=out.with_suffix(".pending")
        result.save(tmp,format="JPEG",quality=90 if kind=="roughness" else 92,subsampling=0,optimize=True)
        if out.exists():
            tmp.unlink();continue
        tmp.replace(out)
        manifest.append({"output":out.name,"native_color":c.name,"native_color_sha256":sha(c),"dimensions":list(result.size),"output_bytes":out.stat().st_size,"output_sha256":sha(out),"transform":"estimated native-resolution roughness from color, lower-tier scalar stats" if kind=="roughness" else "estimated OpenGL +Y normal from native high-pass luminance gradients; calibrated against lower-tier normal variation","source_kind":"derived estimate, NOT official measured PBR map"})
        print("DERIVED",out.name,result.size,out.stat().st_size,flush=True)
manifest=[r for r in manifest if (ROOT/r["output"]).is_file() and sha(ROOT/r["output"])==r["output_sha256"]]
(ROOT/"derived_manifest.json").write_text(json.dumps(manifest,indent=2),encoding="utf-8")
