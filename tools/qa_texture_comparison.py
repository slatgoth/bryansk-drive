"""Build compact matched before/after texture sheets without altering renders."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageOps
BASE=Path(__file__).resolve().parents[1]/"tests"/"textures"
W,H=1200,338
font=lambda n,b=False: ImageFont.truetype("C:/Windows/Fonts/segoe"+("uib" if b else "ui")+".ttf",n)
groups={"01-exterior":list(range(1,6)),"02-cabin":list(range(6,11)),"03-world":list(range(11,16))}
before={int(p.name.split('-')[0]):p for p in (BASE/'before').glob('*.png')}
after={int(p.name.split('-')[0]):p for p in (BASE/'after').glob('*.png')}
if any(i not in before or i not in after for ii in groups.values() for i in ii):
    raise SystemExit("Before and after must both have all 15 matching actual render images.")
for title,indices in groups.items():
    img=Image.new("RGB",(W,100+len(indices)*(H+58)),"#101a23")
    draw=ImageDraw.Draw(img)
    draw.text((22,20),"DRIVELAB • TEXTURE AUDIT RC3 → RC4",font=font(30,True),fill="#8ae6c5")
    draw.text((W-24,24),title.split('-')[1].upper(),font=font(24,True),fill="#eaf4f8",anchor="ra")
    draw.text((20,62),"ДО / BEFORE",font=font(20,True),fill="#f3bd82")
    draw.text((610,62),"ПОСЛЕ / AFTER",font=font(20,True),fill="#8ae6c5")
    for row,i in enumerate(indices):
        y=100+row*(H+58)
        draw.rounded_rectangle((12,y,W-12,y+H+46),radius=8,fill="#1f2c37")
        draw.text((24,y+6),before[i].stem,font=font(20,True),fill="#eef5fb")
        for x,path in [(20,before[i]),(610,after[i])]:
            with Image.open(path) as im:res=ImageOps.pad(im.convert("RGB"),(570,321),color="#101820",method=Image.Resampling.LANCZOS)
            img.paste(res,(x,y+38))
    path=BASE/(title+".jpg")
    img.save(path,quality=91,optimize=True)
    print(path, path.stat().st_size)
