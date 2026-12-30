"""Writes what the Python version answers, so that the Swift tests can compare.

    python make_fixtures.py PATH/TO/mon-ocr [FOLDER]

Without FOLDER the small set in MonCoreTests/Fixtures is written. With it, a larger one with whole pages; test with it by
setting LOIKMON_FIXTURES=FOLDER. Run this again after a change of the spelling rules in mon-ocr, then fix the Swift side.
"""
import json
import random
import sys
from pathlib import Path

sys.path.insert(0, sys.argv[1])
ROOT = Path(sys.argv[1])
import numpy as np
from PIL import Image, ImageDraw, ImageFont

from monocr import blocks, margins, read_pdf, text
from monocr.read_page import to_text

large = len(sys.argv) > 2
out = Path(sys.argv[2]) if large else Path(__file__).parent / "MonCoreTests/Fixtures"
out.mkdir(parents=True, exist_ok=True)
rng = random.Random(7)


def write(name, data):
    (out / f"{name}.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


lines = [l for l in (ROOT / "input/text/MonText4OCR.txt").read_text(encoding="utf-8-sig").splitlines() if l.strip()]
pages = [p.read_text(encoding="utf-8-sig") for p in sorted((ROOT / "input/pages/train").glob("*.txt"))]
if not large:
    lines = rng.sample(lines, min(120, len(lines)))
else:
    lines += [l for p in pages for l in p.splitlines() if l.strip()]

SWAPS = [("င", "ၚ"), ("ို", "ီု"), ("ီ", "ဳ"), ("ဝ", "၀"), ("၀", "ဝ"), (" ", ""), ("ၛ", "ဇျ"), ("ှ်", "်ှ"), ("်", "််"), ("-", "−"),
         ("(", " ("), (" ", "\u200b"), (" ", "\u00a0 "), ("ာ", "ဲာ"), ("။", "။**"), (" ", "OK"), (" ", "=")]


def damaged(line):
    for a, b in rng.sample(SWAPS, 4):
        line = "".join(b if c == a and rng.random() < .5 else c for c in line) if len(a) == 1 else line.replace(a, b)
    return line


cases = lines + [damaged(l) for l in lines for _ in range(3 if large else 2)]
burmese = ["မြန်မာနိုင်ငံသည် အရှေ့တောင်အာရှရှိ နိုင်ငံတစ်နိုင်ငံဖြစ်သည်", "ကျွန်တော်တို့၏ စာကြည့်တိုက်သို့ လာပါ", "သင်ခန်းစာ ၁။ မြန်မာစာ (Burmese) ဖတ်ခြင်း"]
cases += burmese + [damaged(b) for b in burmese for _ in range(20)] + [f"{a} = {b}" for a, b in zip(lines, burmese * 9)]
write("normalize", [[c, text.normalize(c)] for c in cases])
write("syllables", [[c, text.syllables(c)] for c in cases[:200 if not large else None]])


def answer(k):
    ls = [damaged(rng.choice(lines)) for _ in range(k)]
    out = []
    for l in ls:
        l = l.replace("&", "&amp;").replace("<", "&lt;")
        kind = rng.random()
        out.append(f"<h2>{l}</h2>" if kind < .1 else f"<p>{l}<br>{rng.choice(ls)}</p>" if kind < .3 else f"<p><b>{l}</b>&#x1000;&nbsp;&#4096;</p>" if kind < .4 else
                   "<table>" + "".join("<tr>" + "".join(f"<td>{w}" for w in rng.choice(ls).split()[:rng.randint(1, 4)]) for _ in range(3)) + "</table>" if kind < .5 else f"<p>{l}</p>")
    return "".join(out) + rng.choice(["", "<table><tr><td>က<td>ခ"])


write("answers", [[a, to_text(a)] for a in (answer(rng.randint(1, 6)) for _ in range(400 if large else 25))])

styled = []
for _ in range(300 if large else 40):
    letters = [(rng.random() < .4, rng.random() < .3, rng.choice(["က", "မန် ", " ဂှ်", "a", "\n", " | ", "b c", "<", "OK"])) for _ in range(rng.randint(1, 8))]
    m = text.marked(letters)
    what = rng.choice(["မန်", "က", "a", "b c", "ဂှ်မန်", "OK"])
    styled.append({"letters": letters, "marked": m, "pieces": text.styled(m), "what": what, "replaced": text.replace_styled(m, what, "ၜဳ")})
write("styled", styled)

layouts = []
for _ in range(200 if large else 30):
    found = [{"label": rng.choice(["Text", "Section-Header", "Picture"]), "box": [x, y, x + rng.randint(20, 400), y + rng.randint(5, 300)], "count": rng.randint(1, 900)}
             for x, y in ((rng.randint(0, 500), rng.randint(0, 600)) for _ in range(rng.randint(0, 14)))]
    raw = json.dumps([{"label": b["label"], "bbox": " ".join(map(str, b["box"])), "count": b["count"]} for b in found])
    lengths = [rng.randint(1, 900) for _ in range(rng.randint(0, 14))]
    counts = blocks.sizes(found, sum(lengths))
    layouts.append({"raw": raw, "lengths": lengths, "sizes": counts, "match": blocks.match(lengths, counts), "found": len(blocks.parse(raw))})
write("layouts", layouts)


def pixels(im):
    return {"width": im.width, "height": im.height, "pixels": np.asarray(im.convert("RGB")).ravel().tolist()}


small = Image.fromarray(np.random.default_rng(3).integers(0, 256, (23, 31, 3), dtype=np.uint8))
write("resized", {"image": pixels(small), "sizes": [{"method": n, "to": pixels(small.resize(s, m))} for n, m in (
    ("bicubic", Image.Resampling.BICUBIC), ("lanczos", Image.Resampling.LANCZOS)) for s in ((64, 32), (17, 40), (9, 8))],
    "turned": [[t, pixels(small.rotate(-t, expand=True))] for t in (90, 180, 270)]})

if large:
    font = ImageFont.truetype(str(ROOT / "input/fonts/Pyidaungsu-2.5_Regular.ttf"), 22)
    book, short = {}, [l[:60] for l in lines]
    for n in range(1, 25):
        im = Image.new("L", (700, 1000), 236)
        d = ImageDraw.Draw(im)
        dx, dy = rng.randint(-6, 6), rng.randint(-6, 6)
        if n % 7:
            d.text((90 + dx, 45 + dy), "ဝေါဟာမန်တြေံ" if n % 2 else "ကဏ္ဍဘာသာမန်", font=font, fill=20)
            d.text((600 + dx, 45 + dy), str(n), font=font, fill=20)
        if n % 3 == 0:
            d.text((340 + dx, 940 + dy), f"- {n} -", font=font, fill=20)
        for y in range(110, 900 if n % 5 else 400, 40):
            d.text((60 + dx, y + dy), rng.choice(short), font=font, fill=30)
        noise = np.random.default_rng(n).normal(0, 6, (1000, 700))
        book[n] = np.clip(np.asarray(im) + noise, 0, 255).astype(np.uint8)
        (out / f"book{n:02d}.gray").write_bytes(book[n].tobytes())
    write("book", {str(n): list(b) for n, b in margins.bodies(book).items()})
    sizes = {}
    for f in sorted((ROOT / "input/pages/train").glob("*.png")):
        im = Image.open(f).convert("RGB")
        im = im.resize((round(im.width * .5), round(im.height * .5)))
        (out / f"{f.stem}.rgb").write_bytes(im.tobytes())
        clean = read_pdf.without_show_through(im)
        parts = read_pdf.halves(im)
        w, h = im.width // 32 * 32 + 32, im.height // 32 * 32
        sizes[f.stem] = {"width": im.width, "height": im.height, "clean": int(np.asarray(clean).astype(int).sum()), "halves": [list(p.size) for p in parts],
                         "to": [w, h], "resized": int((np.asarray(im.resize((w, im.height), Image.Resampling.BICUBIC).resize((w, h), Image.Resampling.BICUBIC)).astype(int) * (np.arange(w * h * 3).reshape(h, w, 3) % 251)).sum())}
    write("pages", sizes)
