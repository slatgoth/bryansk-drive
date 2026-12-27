from pathlib import Path
import urllib.request, zipfile, hashlib, concurrent.futures, tempfile, json
from PIL import Image
P=Path(__file__).resolve().parents[1]/'assets/textures_high/vehicle_exterior'
P.mkdir(parents=True,exist_ok=True)
sets={'Rubber001':['Color','NormalGL','Roughness'],'Plastic012A':['Color','NormalGL','Roughness'],'Plastic006':['Color','NormalGL','Roughness'],'Metal050A':['Color','NormalGL','Roughness','Metalness']}
def download(item):
    asset,maps=item
    url=f'https://ambientcg.com/get?file={asset}_4K-JPG.zip'
    with tempfile.TemporaryDirectory() as t:
        f=Path(t)/'source.zip'
        for i in range(3):
            try:
                req=urllib.request.Request(url,headers={'User-Agent':'DriveLab asset download/1.0'})
                with urllib.request.urlopen(req,timeout=60) as r,open(f,'wb') as out:
                    while chunk:=r.read(1024*1024):out.write(chunk)
                with zipfile.ZipFile(f) as z:
                    rows=[]
                    for m in maps:
                        n=next(n for n in z.namelist() if n.endswith('_'+m+'.jpg'))
                        data=z.read(n)
                        dest=P/f'{asset}_1K-JPG_{m}.jpg'
                        dest.write_bytes(data)
                        with Image.open(dest) as im: assert im.size==(4096,4096),(dest,im.size)
                        rows.append({'file':dest.name,'sha256':hashlib.sha256(data).hexdigest(),'source_member':n,'url':url,'license':'CC0 1.0'})
                print(asset,'PASS',flush=True)
                return rows
            except Exception as e: print(asset,'retry',i,str(e),flush=True)
    return []
with concurrent.futures.ThreadPoolExecutor(max_workers=4) as e:
    rows=[r for group in e.map(download,sets.items()) for r in group]
(P/'source-manifest.json').write_text(json.dumps(rows,indent=2))
print('validated maps:', len(rows),flush=True)
