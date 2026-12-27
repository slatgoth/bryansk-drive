"""Independent actual viewport render comparison; does not alter source renders."""
from pathlib import Path
from statistics import median
import json
import argparse
from PIL import Image,ImageDraw,ImageFont
import numpy as np
root=Path(__file__).resolve().parents[1]/"tests/pbr"
parser=argparse.ArgumentParser()
parser.add_argument("--after",default="after",choices=["after","final"])
args=parser.parse_args()
before,after=root/"before",root/args.after
prefix="final-" if args.after=="final" else ""
a=json.loads((before/"audit.json").read_text())
b=json.loads((after/"audit.json").read_text())
font=ImageFont.truetype("arial.ttf",22)
small=ImageFont.truetype("arial.ttf",18)
frames=sorted(f.name for f in before.glob("*.png"))
assert frames and all((after/f).is_file() for f in frames),"Missing matched after frames"
report={"renderer":{"before":a["renderer"],"after":b["renderer"]},"adapter":b["adapter"],"resolution":b["resolution"],"performance":{},"materials":{},"image_lighting_response":{},"checks":{}}
for name in a["samples"]:
 report["performance"][name]={k:{"min":min(v["samples"][name]["fps"]),"median":median(v["samples"][name]["fps"]),"draw_median":median(v["samples"][name]["draw_calls"]),"texture_MB":round(median(v["samples"][name]["texture_mem_bytes"])/1e6,2)} for k,v in (("before",a),("after",b))}
forward=root/"forward"
if (forward/"audit.json").is_file():
 fwd=json.loads((forward/"audit.json").read_text())
 report["renderer"]["forward"]=fwd["renderer"]
 for name,v in fwd["samples"].items():
  report["performance"][name]["forward"]={"min":min(v["fps"]),"median":median(v["fps"]),"draw_median":median(v["draw_calls"]),"texture_MB":round(median(v["texture_mem_bytes"])/1e6,2)}
 report["forward_checks"]={"headlights_off_on":fwd["lighting"]["05-exterior-night-off"]["lights_visible"]==0 and fwd["lighting"]["06-exterior-night-on"]["lights_visible"]==2,"three_viewport_mirrors":sum(x["uses"] for x in fwd["materials"]["car"] if x.get("shading")==0 and x.get("albedo")=="(generated/viewport)")==3}
 for page in range((len(frames)+3)//4):
  ff=frames[page*4:(page+1)*4]
  if not all((forward/f).is_file() for f in ff):continue
  w,h=720,405; rh=h+34
  sheet=Image.new("RGB",(w*2,len(ff)*rh+55),"#1d222b"); draw=ImageDraw.Draw(sheet)
  draw.text((10,12),"DRIVELAB PBR  |  COMPATIBILITY     /     FORWARD+",font=font,fill="#dbe5ed")
  for i,name in enumerate(ff):
   y=55+i*rh
   draw.text((10,y),name[:-4].replace("-"," "),font=small,fill="#e1e9f2")
   for x,d in ((0,after),(w,forward)):
    frame=Image.open(d/name); frame.thumbnail((w,h)); sheet.paste(frame,(x,y+27))
  sheet.save(root/f"{prefix}renderer-{page+1}.jpg",quality=88)
for name in b["materials"]:
 report["materials"][name]={k:{"unique":len(rows),"surfaces":sum(x["uses"] for x in rows),"unlit":sum(x["uses"] for x in rows if x.get("shading")==0),"unlit_viewports":sum(x["uses"] for x in rows if x.get("shading")==0 and x.get("albedo")=="(generated/viewport)"),"normals":sum(x["uses"] for x in rows if x.get("normal") and x.get("normal_enabled")),"roughness_mapped":sum(x["uses"] for x in rows if x.get("roughness_map")),"metallic_mapped":sum(x["uses"] for x in rows if x.get("metallic_map")),"ao_mapped":sum(x["uses"] for x in rows if x.get("ao_enabled") and x.get("ao")),"clearcoat":sum(x["uses"] for x in rows if x.get("clearcoat",0)>0),"emissive":sum(x["uses"] for x in rows if x.get("emission_enabled")),"transparent":sum(x["uses"] for x in rows if x.get("transparency",0)),"nonred_rough_maps":sum(x["uses"] for x in rows if x.get("roughness_map") and x.get("roughness_channel")!=0)} for k,v in (("before",a),("after",b)) for rows in [v["materials"][name]]}
for directory,label in ((before,"before"),(after,"after")):
 ims={f:np.asarray(Image.open(directory/f).convert("RGB"),dtype=np.float32)/255 for f in frames}
 for p,q in (("01-exterior-day.png","02-exterior-low-light.png"),("01-exterior-day.png","03-exterior-backlit.png"),("05-exterior-night-off.png","06-exterior-night-on.png")):
  # Difference summarizes whole image incl. sun, sky, shadows; not a BRDF measurement.
  report["image_lighting_response"].setdefault(p+" -> "+q,{})[label]=round(float(np.abs(ims[p]-ims[q]).mean()),4)
if (after/"09-low-angle-dry.png").is_file() and (after/"10-low-angle-wet.png").is_file():
 d=Image.open(after/"09-low-angle-dry.png").convert("RGB")
 w=Image.open(after/"10-low-angle-wet.png").convert("RGB")
 dv=np.asarray(d,dtype=np.float32); wv=np.asarray(w,dtype=np.float32)
 report["wet_dry_difference"]={"mean_absolute_rgb_0to1":round(float(np.abs(dv-wv).mean()/255),4),"note":"Same camera/geometry, changed surface only"}
 sheet=Image.new("RGB",(1440,445),"#1d222b"); draw=ImageDraw.Draw(sheet)
 draw.text((10,7),"DRY     /     WET  |  Same grazing sun and camera",font=font,fill="#dbe5ed")
 for x,im in ((0,d),(720,w)):
  im.thumbnail((720,405)); sheet.paste(im,(x,40))
 sheet.save(root/"final-wet-dry.jpg",quality=88)
checks=report["checks"]
checks["three_live_mirrors"]=report["materials"]["car"]["after"]["unlit_viewports"]==3
checks["no_other_unlit_meshes"]=all(v["after"]["unlit"]==v["after"]["unlit_viewports"] for v in report["materials"].values())
checks["night_headlights_off_on"]=b["lighting"]["05-exterior-night-off"]["lights_visible"]==0 and b["lighting"]["06-exterior-night-on"]["lights_visible"]==2
checks["same_geometry_surface_counts"]=all(v["before"]["surfaces"]==v["after"]["surfaces"] for v in report["materials"].values())
for page in range((len(frames)+3)//4):
 ff=frames[page*4:(page+1)*4]
 w,h=720,405; y0=55; rh=h+34
 sheet=Image.new("RGB",(2*w,len(ff)*rh+y0),"#1d222b")
 draw=ImageDraw.Draw(sheet)
 draw.text((10,12),"DRIVELAB PBR  |  BEFORE (RC4)     /     AFTER (RC5)",font=font,fill="#dbe5ed")
 for i,name in enumerate(ff):
  y=y0+i*rh
  draw.text((10,y),name[:-4].replace("-"," "),font=small,fill="#e1e9f2")
  for x,d in ((0,before),(w,after)):
   im=Image.open(d/name); im.thumbnail((w,h)); sheet.paste(im,(x,y+27))
 sheet.save(root/f"{prefix}compare-{page+1}.jpg",quality=88)
(root/f"{prefix}summary.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
print(json.dumps(report,indent=2))
