"""Build paired, local visual-audit comparison pages from real before/after PNGs."""
from __future__ import annotations

import argparse
from html import escape
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[1] / "tests" / "audit"
PAGES = [
    ("01-exterior", "EXTERIOR / КУЗОВ", [
        (1, "Front"), (2, "Rear"), (3, "Left side"), (4, "Right side"),
        (5, "Top"), (6, "Front-left"), (7, "Front-right"), (8, "Rear-left"), (9, "Rear-right"),
    ]),
    ("02-closeups", "CLOSE-UPS / ДЕТАЛИ", [
        (10, "Wheel 1"), (11, "Wheel 2"), (12, "Wheel 3"), (13, "Wheel 4"),
        (14, "Left mirror"), (15, "Right mirror"), (16, "Left headlamp"), (17, "Right headlamp"),
        (18, "Left tail lamp"), (19, "Right tail lamp"),
    ]),
    ("03-cabin", "CABIN / САЛОН", [
        (20, "Driver's seat"), (21, "Passenger's seat"), (22, "Back seat"),
        (23, "Console"), (24, "Pedals"), (26, "Steered wheel"), (29, "Night cockpit"),
        (36, "Rolling cockpit"), (37, "Driver HUD"),
    ]),
    ("04-controls", "CONTROLS / УПРАВЛЕНИЕ", [
        (25, "Left steering"), (27, "Right steering"), (28, "Lights and wipers"),
        (30, "Low beam / front"), (31, "Night / rear"), (32, "High beam"),
        (33, "Brake and reverse"), (34, "Orbit camera"), (35, "Rolling wheels"), (38, "Orbit HUD"),
    ]),
]

BG = "#101820"
PANEL = "#1c2934"
TEXT = "#eef5fb"
MUTED = "#a9becd"
ACCENT = "#8ae6c5"
BEFORE = "#f4bf83"
GAP = 20
MARGIN = 32
THUMB = (584, 329)
PAIR_W = THUMB[0] * 2 + 38
PAIR_H = THUMB[1] + 88
HEADER_H = 126


def font(size: int, bold: bool = False):
    names = [
        Path("C:/Windows/Fonts") / ("segoeuib.ttf" if bold else "segoeui.ttf"),
        Path("/usr/share/fonts/truetype/dejavu") / ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"),
        Path("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"),
    ]
    for name in names:
        try:
            return ImageFont.truetype(str(name), size)
        except OSError:
            pass
    return ImageFont.load_default(size=size)


def fit(path: Path) -> Image.Image:
    with Image.open(path) as source:
        im = source.convert("RGB")
        return ImageOps.pad(im, THUMB, method=Image.Resampling.LANCZOS, color="#0b1014")


def get_files(directory: Path) -> dict[str, Path]:
    return {p.name: p for p in directory.glob("*.png") if p.is_file()}


def label_for(name: str) -> str:
    return name.rsplit(".", 1)[0].replace("_", " ")


def collect(before: Path, after: Path):
    old, new = get_files(before), get_files(after)
    if not old or not new:
        raise SystemExit("Both folders must contain actual before and after PNG files.")
    missing, extra = sorted(old.keys() - new.keys()), sorted(new.keys() - old.keys())
    if missing:
        print("Before shots without matching after image (not paired):", ", ".join(missing))
    if extra:
        print("After-only shots (not labeled as a comparison):", ", ".join(extra))
    paired = {n: (old[n], new[n]) for n in sorted(old.keys() & new.keys())}
    if not paired:
        raise SystemExit("No identically named PNGs found.")
    by_number = {int(n.split("_")[0]): n for n in paired if n.split("_")[0].isdigit()}
    used = set()
    pages = []
    for stem, title, labels in PAGES:
        entries = [(by_number[i], t) for i, t in labels if i in by_number]
        if entries:
            pages.append((stem, title, entries))
            used.update(n for n, _ in entries)
    remaining = [(n, label_for(n)) for n in paired if n not in used]
    if remaining:
        for i in range(0, len(remaining), 10):
            pages.append((f"05-other-{i//10+1:02}", "OTHER MATCHED SHOTS", remaining[i:i+10]))
    return paired, pages, missing, extra


def page_image(title: str, entries: list[tuple[str, str]], paired, page_n: int, total: int, preview: bool) -> Image.Image:
    width = MARGIN * 2 + PAIR_W * 2 + GAP
    rows = (len(entries) + 1) // 2
    height = HEADER_H + rows * (PAIR_H + GAP) + 46
    canvas = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(canvas)
    draw.text((MARGIN, 22), "DRIVELAB  •  VISUAL AUDIT", fill=ACCENT, font=font(27, True))
    draw.text((MARGIN, 57), title, fill=TEXT, font=font(42, True))
    draw.text((width - MARGIN, 28), f"{page_n:02} / {total:02}", fill=MUTED, font=font(30, True), anchor="ra")
    draw.text((width - MARGIN, 71), "LAYOUT PREVIEW ONLY" if preview else "0.7  →  0.8   |   matched in-game renders",
              fill=BEFORE if preview else MUTED, font=font(25), anchor="ra")
    draw.line((MARGIN, 111, width-MARGIN, 111), fill="#384954", width=2)
    for i, (name, title) in enumerate(entries):
        x = MARGIN + (i % 2) * (PAIR_W + GAP)
        y = HEADER_H + (i // 2) * (PAIR_H + GAP)
        draw.rounded_rectangle((x, y, x+PAIR_W, y+PAIR_H), radius=13, fill=PANEL)
        tag = name.split("_")[0]
        draw.text((x+12, y+8), f"{tag}  {title}", fill=TEXT, font=font(24, True))
        lx, rx, top = x+12, x+26+THUMB[0], y+70
        draw.text((lx, y+41), "PREVIEW A" if preview else "ДО / BEFORE", fill=BEFORE, font=font(20, True))
        draw.text((rx, y+41), "PREVIEW B" if preview else "ПОСЛЕ / AFTER", fill=ACCENT, font=font(20, True))
        for pos, path in zip((lx, rx), paired[name]):
            canvas.paste(fit(path), (pos, top))
            draw.rectangle((pos, top, pos+THUMB[0]-1, top+THUMB[1]-1), outline="#435563", width=1)
    draw.text((MARGIN, height-34), "Original 1920 × 1080 screenshots remain in before/ and after/; open individual images in index.html.",
              fill=MUTED, font=font(22))
    return canvas


def save_compact(image: Image.Image, path: Path):
    for quality in (93, 88, 82, 74, 65):
        image.save(path, format="JPEG", quality=quality, optimize=True, progressive=True, subsampling=0)
        if path.stat().st_size < 5_000_000:
            break
    if path.stat().st_size >= 5_000_000:
        raise RuntimeError(f"Comparison page exceeds 5 MB: {path}")


def relative_url(path: Path, base: Path) -> str:
    import os
    from urllib.parse import quote
    try:
        relative = os.path.relpath(path.absolute(), base.absolute())
    except ValueError:
        return path.resolve().as_uri()
    return quote(Path(relative).as_posix(), safe="/.-_")


def write_html(paired, pages, directory: Path, missing, extra, preview):
    label_a, label_b = ("Preview A", "Preview B") if preview else ("До / Before", "После / After")
    body = [
        '<!doctype html><html lang="ru"><head><meta charset="utf-8">',
        '<meta name="viewport" content="width=device-width, initial-scale=1">',
        '<title>DriveLab visual audit</title><style>',
        'body{background:#101820;color:#eef5fb;font:16px/1.5 system-ui,sans-serif;max-width:1450px;margin:32px auto;padding:0 20px}',
        'h1,h2{color:#8ae6c5}a{color:#8ae6c5}article{background:#1c2934;border-radius:12px;padding:12px;margin:18px 0}',
        '.pair{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:16px}.pair img{width:100%;height:auto;display:block;margin-top:8px;border-radius:6px}',
        '.old{color:#f4bf83}.new{color:#8ae6c5}h3{margin:0 0 8px}small{color:#a9becd}@media(max-width:700px){body{padding:0 10px}.pair{gap:6px}}',
        '</style></head><body><h1>DriveLab — visual audit</h1>',
        '<p>Layout preview only; not a genuine comparison.</p>' if preview else '<p>0.7 → 0.8 · Actual in-game renders. Click either image to open its full-resolution original.</p>',
    ]
    if missing or extra:
        body.append(f"<p><small>Before-only: {len(missing)}; after-only: {len(extra)}. Only identical filenames are paired.</small></p>")
    body.append("<nav>Sheets: " + " · ".join(f'<a href="{escape(stem)}.jpg">{escape(title)}</a>' for stem, title, _ in pages) + "</nav>")
    for stem, title, entries in pages:
        body.append(f'<section><h2>{escape(title)}</h2>')
        for name, description in entries:
            a, b = [relative_url(p, directory) for p in paired[name]]
            body.append(f'<article><h3>{escape(name.split("_")[0])} {escape(description)}</h3><div class="pair">'
                        f'<div class="old">{label_a}<a href="{a}"><img loading="lazy" src="{a}" alt="{escape(description)} before"></a></div>'
                        f'<div class="new">{label_b}<a href="{b}"><img loading="lazy" src="{b}" alt="{escape(description)} after"></a></div>'
                        '</div></article>')
        body.append("</section>")
    body.append("</body></html>")
    (directory / "index.html").write_text("\n".join(body), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", type=Path, default=ROOT / "before")
    parser.add_argument("--after", type=Path, default=ROOT / "after")
    parser.add_argument("--output", type=Path, default=ROOT / "comparison")
    parser.add_argument("--preview", action="store_true", help="Allow identical input folders solely to test layout; mark preview clearly.")
    args = parser.parse_args()
    if args.before.resolve() == args.after.resolve() and not args.preview:
        parser.error("Before and after must differ; use --preview only for layout tests.")
    if args.output.resolve() in (args.before.resolve(), args.after.resolve()):
        parser.error("Output must be separate from source screenshots.")
    paired, pages, missing, extra = collect(args.before, args.after)
    args.output.mkdir(parents=True, exist_ok=True)
    for i, (stem, title, entries) in enumerate(pages, 1):
        output = args.output / f"{stem}.jpg"
        save_compact(page_image(title, entries, paired, i, len(pages), args.preview), output)
        print(f"{output}: {len(entries)} pairs, {output.stat().st_size/1_000_000:.2f} MB")
    write_html(paired, pages, args.output, missing, extra, args.preview)
    print(f"{len(paired)} matched pairs; clickable index: {args.output / 'index.html'}")


if __name__ == "__main__":
    main()

