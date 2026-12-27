from pathlib import Path
src=Path("tools/download_cabin_4k.py").read_text(encoding="utf-8-sig")
src=src[:src.index("manifest=[]")]
src=src.replace('[("Color","color"),("Roughness","roughness"),("NormalGL","normalgl")]','[("Color","color")]')
exec(src)
manifest=[]
with ThreadPoolExecutor(max_workers=2) as pool:
    jobs={pool.submit(process,item):item for item in SETS.items() if item[0] in ("rubber","headliner")}
    for f in as_completed(jobs):
        try:manifest.extend(f.result())
        except Exception as e:print("FAILED",jobs[f],repr(e),flush=True)
        (ROOT/"priority_manifest.json").write_text(json.dumps(sorted(manifest,key=lambda x:x["output"]),indent=2),encoding="utf-8")
