"""Compare measured actual scene frames across RC5 and RC6 profiles."""
from pathlib import Path
import json
from PIL import Image,ImageDraw,ImageFont
p=Path(__file__).resolve().parents[1]/"tests/gi"
profiles=[d for d in ("before","fast","balanced","high","final","compat") if (p/d/"gi_metrics.json").is_file()]
data={d:json.loads((p/d/"gi_metrics.json").read_text()) for d in profiles}
stages=[k for k,v in data["before"].items() if isinstance(v,dict) and "avg_fps" in v]
summary={}
for d,dataset in data.items():
 summary[d]={"renderer":dataset["renderer"],"resolution":dataset["resolution"],"stages":{}}
 for k in stages:
  v=dataset[k]
  summary[d]["stages"][k]={n:round(v[n],3) if isinstance(v[n],float) else v[n] for n in ("avg_fps","p95_ms","p99_ms","max_ms","speed_kmh","displacement_m","sdfgi","ssr","ssil","ssao","sky","headlights_visible","texture_bytes","video_bytes")}
 summary[d]["moving_valid"]=all(dataset[k]["speed_kmh"]>=5 and dataset[k]["displacement_m"]>=2 for k in stages if "-moving-" in k)
 summary[d]["target_60_avg"]=all(dataset[k]["avg_fps"]>=60 for k in stages)
 summary[d]["target_60_p95"]=all(dataset[k]["p95_ms"]<=1000/60 for k in stages)
 summary[d]["headlights_night"]=all(dataset[k]["headlights_visible"]==2 for k in stages if "-night-" in k)
 print(d,summary[d]["renderer"],"moving",summary[d]["moving_valid"],"fps>=60",summary[d]["target_60_avg"],"p95<=16.7",summary[d]["target_60_p95"])
 for k in stages:
  v=dataset[k];print(f"  {k:25} {v['avg_fps']:6.1f} fps, p95 {v['p95_ms']:5.1f}ms, p99 {v['p99_ms']:5.1f}ms, max {v['max_ms']:5.1f}ms; speed {v['speed_kmh']:.1f} {v['displacement_m']:.1f}m")
font=ImageFont.truetype("arial.ttf",18)
small=ImageFont.truetype("arial.ttf",15)
files=sorted((p/"before").glob("*.png"))
for page in range((len(files)+2)//3):
 rows=files[page*3:page*3+3]
 w,h=480,270; rh=h+28
 sheet=Image.new("RGB",(w*len(profiles),rh*len(rows)+40),"#202630")
 draw=ImageDraw.Draw(sheet)
 for i,d in enumerate(profiles):
  draw.text((w*i+10,8),d.upper(),font=font,fill="#ecf1f8")
  for j,f in enumerate(rows):
   y=40+j*rh
   q=p/d/f.name
   if q.is_file():
    im=Image.open(q);im.thumbnail((w,h));sheet.paste(im,(i*w,y+24))
   draw.text((i*w+5,y),f.stem,font=small,fill="#ecf1f8")
 sheet.save(p/f"comparison-{page+1}.jpg",quality=88)
(p/"summary.json").write_text(json.dumps(summary,indent=2),encoding="utf-8")
