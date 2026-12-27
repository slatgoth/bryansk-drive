"""Set VRAM-friendly import options for DriveLab's 3D PBR texture library.
Run after Godot imports the images once; then run Godot --headless --import again.
Only edits assets/textures/*.import metadata, never originals or unrelated files.
"""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1] / "assets" / "textures"
changed = []
for path in sorted(root.rglob("*.import")):
    txt = path.read_text(encoding="utf-8-sig")
    if 'importer="texture"' not in txt:
        continue
    original = txt
    name = path.name.lower()
    # RGB albedo stays color-correct. For normal maps, use Godot's RGTC XY path.
    is_normal = "normal" in name and "roughness" not in name
    options = {
        "compress/mode": "2",
        "compress/normal_map": "1" if is_normal else "2",
        "mipmaps/generate": "true",
        "process/normal_map_invert_y": "false",
    }
    for key, value in options.items():
        pattern = rf"(?m)^{re.escape(key)}=.*$"
        if re.search(pattern, txt):
            txt = re.sub(pattern, f"{key}={value}", txt)
    if txt != original:
        path.write_text(txt, encoding="utf-8")
        changed.append(path.relative_to(root).as_posix())
print(f"3D PBR import metadata updated: {len(changed)}")
for name in changed:
    print(name)
