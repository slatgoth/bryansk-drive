"""Inventory RC4 textures, validate images, import settings and recorded provenance.
Reads source assets and real-render metrics; does not modify production materials.
"""
from pathlib import Path
import argparse, collections, hashlib, json, statistics, re
from PIL import Image
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
ASSETS=ROOT/"assets"/"textures"
PROVIDERS={
 "ambientCG":{"license":"CC0 1.0","license_url":"https://docs.ambientcg.com/license/","asset_page":"https://ambientcg.com/a/"},
 "Poly Haven":{"license":"CC0 1.0","license_url":"https://polyhaven.com/license","asset_page":"https://polyhaven.com/a/"},
}
# Primary provider pages independently opened/searched by this audit.
# Grass_ground English page temporary tool-access error; localized official page confirms same asset and CC0.
PRIMARY_LINKS={
 "ambientCG":["https://ambientcg.com/view?id="+a for a in ["Plastic012A","Plastic006","Metal050A","Rubber001","Rubber002","Plastic012B","Leather026","Fabric063","Rubber004","Fabric001"]],
 "Poly Haven":["https://polyhaven.com/a/"+a for a in ["asphalt_02","clean_asphalt","concrete_floor_01","concrete_pavement_02","brick_wall_001","grey_plaster","bark_brown_01"]]+["https://polyhaven.com/hi/a/grass_ground"],
}
def role(name):
    low=name.lower()
    if "normal" in low or "nor_gl" in low: return "normal"
    if "roughness" in low or "rough" in low: return "roughness"
    if "metalness" in low or "metallic" in low: return "metallic"
    if "color" in low or "albedo" in low or "diff" in low: return "albedo"
    return "other"
def digest(p,alg):
    h=hashlib.new(alg);h.update(p.read_bytes());return h.hexdigest()
def scan_image(p):
    with Image.open(p) as im:
        im.load()
        w,h=im.size
        rgba=np.asarray(im.convert("RGB"),dtype=np.float32)
    # Seam ratio is diagnostic only: adjacent wrapped edges compared to internal neighbors.
    # Near-flat maps may yield unstable ratios, hence include absolute pixel difference.
    edge=np.mean([abs(rgba[0]-rgba[-1]).mean(),abs(rgba[:,0]-rgba[:,-1]).mean()])
    internal=np.mean([abs(rgba[1:]-rgba[:-1]).mean(),abs(rgba[:,1:]-rgba[:,:-1]).mean()])
    channels=rgba.mean(axis=(0,1))
    rec={"path":str(p.relative_to(ROOT)).replace("\\","/"),"category":p.relative_to(ASSETS).parts[0],
         "role":role(p.name),"width":w,"height":h,"bytes":p.stat().st_size,
         "sha256":digest(p,"sha256"),"mean_rgb":[round(float(c),1) for c in channels],
         "std_rgb":[round(float(c),1) for c in rgba.std(axis=(0,1))],
         "tile_edge_delta":round(float(edge),2),"tile_internal_delta":round(float(internal),2),
         "tile_ratio":round(float(edge/max(internal,.25)),2),
         "approx_RGBA8_mips_bytes":round(w*h*4*4/3)}
    imp=Path(str(p)+".import")
    if imp.exists():
        t=imp.read_text(encoding="utf-8-sig")
        rec["import"]={k:v.strip() for k,v in re.findall(r"^([\w/]+)=(.*)$",t,re.M) if k in ["compress/mode","compress/normal_map","mipmaps/generate","process/fix_alpha_border","detect_3d/compress_to"]}
    else:rec["import"]=None
    return rec
def metrics(which):
    f=ROOT/"tests"/"textures"/which/"metrics.json"
    if not f.exists():return None
    d=json.loads(f.read_text(encoding="utf-8-sig"))
    result={"resolution":d["resolution"],"performance":{},"coverage":{}}
    for k,s in d["samples"].items():
        result["performance"][k]={q:{"min":min(v),"median":statistics.median(v),"max":max(v)} for q,v in s.items()}
    for k,m in d.get("materials",{}).items():
        used=sum(x["uses"] for x in m)
        result["coverage"][k]={"unique_materials":len(m),"mesh_surface_uses":used}
        for channel in ["albedo","normal","roughness","metallic"]:
            tex=[x for x in m if x[channel] and not x[channel].startswith("(")]
            result["coverage"][k][channel]={"unique_textured_materials":len(tex),"mesh_surface_uses":sum(x["uses"] for x in tex),"resource_paths":sorted(set(x[channel] for x in tex))}
    return result
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out",type=Path,default=ROOT/"tests"/"textures"/"inventory.json")
    args=parser.parse_args()
    files=sorted(p for p in ASSETS.rglob("*") if p.suffix.lower() in [".jpg",".jpeg",".png",".webp",".tga"])
    rows=[]; warnings=[]; failures=[]
    for p in files:
        try:r=scan_image(p)
        except Exception as e:failures.append(str(p)+": "+str(e));continue
        rows.append(r)
        if max(r["width"],r["height"])>2048:failures.append(r["path"]+" exceeds 2K asset budget")
        if r["import"] is None:warnings.append(r["path"]+" missing .import metadata")
        elif r["import"].get("mipmaps/generate")!="true":warnings.append(r["path"]+" mipmaps disabled")
        if r["import"] and r["import"].get("compress/mode")!="2":warnings.append(r["path"]+" not VRAM-compressed")
        if r["import"] and r["role"]=="normal" and r["import"].get("compress/normal_map")!="1":warnings.append(r["path"]+" not imported as a normal map")
        if r["role"]=="normal" and (r["mean_rgb"][2]<145 or r["mean_rgb"][2]<max(r["mean_rgb"][:2])):warnings.append(r["path"]+" unusual mean normal direction")
        if r["role"]=="roughness" and max(r["mean_rgb"])-min(r["mean_rgb"])>8:warnings.append(r["path"]+" non-grey roughness channel")
        if r["tile_edge_delta"]>8 and r["tile_ratio"]>3:warnings.append(r["path"]+" visible seam risk, check actual wrap")
    grouped={}
    for cat in sorted(set(r["category"] for r in rows)):
        rr=[r for r in rows if r["category"]==cat]
        grouped[cat]={"file_count":len(rr),"bytes":sum(r["bytes"] for r in rr),"dimensions":dict(collections.Counter(f'{r["width"]}x{r["height"]}' for r in rr)),"roles":dict(collections.Counter(r["role"] for r in rr))}
    manifests=[]
    for p in sorted(ASSETS.rglob("*.json")):
        try:d=json.loads(p.read_text(encoding="utf-8-sig"))
        except Exception as e:failures.append(str(p)+": "+str(e));continue
        manifests.append({"file":str(p.relative_to(ROOT)).replace("\\","/"),"data":d})
        if isinstance(d,dict):
            for a in d.get("assets",[])+d.get("derived_facades",[]):
                if not isinstance(a,dict):continue
                for m in a.get("maps",{}).values():
                    if not isinstance(m,dict) or not m.get("file"):continue
                    local=p.parent/m["file"]
                    if not local.exists():failures.append("Manifest file absent: "+str(local));continue
                    for alg in ("md5","sha256"):
                        if m.get(alg) and digest(local,alg)!=m[alg]:failures.append("Hash mismatch: "+str(local))
    report={"file_count":len(rows),"total_bytes":sum(r["bytes"] for r in rows),"approx_RGBA8_mips_bytes":sum(r["approx_RGBA8_mips_bytes"] for r in rows),
            "categories":grouped,"providers":PROVIDERS,"primary_asset_pages_verified":PRIMARY_LINKS,"provenance_documents":["assets/textures/vehicle_interior/SOURCES.md","data/VEHICLE_EXTERIOR_TEXTURES.md","assets/textures/world/manifest.json"],"manifests":manifests,"files":rows,"warnings":warnings,"failures":failures,
            "render":{"before":metrics("before"),"after":metrics("after")}}
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding="utf-8")
    print("Texture inventory",len(rows),"files",round(report["total_bytes"]/2**20,2),"MiB; conservative raw RGBA8+mips estimate",round(report["approx_RGBA8_mips_bytes"]/2**20,2),"MiB")
    for cat,info in grouped.items():print(cat,info)
    for x in failures:print("FAIL",x)
    for x in warnings:print("WARN",x)
    print("Report",args.out)
    return 1 if failures else 0
if __name__=="__main__": raise SystemExit(main())



