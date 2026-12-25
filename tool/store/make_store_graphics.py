"""Builds the captioned store screenshots and the Play feature graphic.

    STORE_SHOTS=<captures> flutter test test/store
    python tool/store/make_store_graphics.py <captures> <out> [lang ...]

The screens are the app's own (test/store); this only frames and captions them.
Captions are in captions.json next to this file. Needs Google Chrome.
"""
import base64, html, json, os, pathlib, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")
LIME, DARK, PAPER, CORAL, SEA = "#C2EE67", "#071A14", "#F6F6EE", "#F57F66", "#0F7C98"
INK = "#0B1F17"
ART = {"k": "#0F1E17", "r": "#E2604A", "o": "#A9D94A", "s": "#6E8F6A", "i": "#1782A3", ".": "#F6F6EE"}

# target -> (folder, width, height, capture kind)
TARGETS = {
    "play-phone": (1080, 1920, "phone"),
    "play-tablet7": (1080, 1920, "tablet"),
    "play-tablet10": (2160, 3840, "tablet"),
    "iphone-6.3": (1206, 2622, "phone"),
    "iphone-6.1": (1179, 2556, "phone"),
    "ipad-13": (2064, 2752, "tablet"),
    "ipad-12.9": (2048, 2732, "tablet"),
}
# (file, background, text, sub text, scene)
SHOTS = [
    ("01-reveal", LIME, INK, "#2C4A1E", "board"),
    ("02-learn", DARK, PAPER, "#A9C2B4", "coach"),
    ("03-logic", CORAL, INK, "#4A1C12", "hint"),
    ("04-gallery", PAPER, INK, "#47604F", "gallery"),
    ("05-daily", LIME, INK, "#2C4A1E", "daily"),
    ("06-solve", SEA, "#FFFFFF", "#D3EDF4", "complete"),
    ("07-offline", DARK, PAPER, "#A9C2B4", "board-dark"),
    ("08-themes", CORAL, INK, "#4A1C12", "themes"),
]


def picture(slug):
    body = (ROOT / f"content/campaign/{slug}.txt").read_text(encoding="utf-8").split("---", 1)[1]
    return body.split()


def clue(line):
    return [len(r) for r in "".join("#" if c != "." else " " for c in line).split()] or [0]


def tile(slug, cell, solved_rows):
    """The picture as a puzzle: color above, bare grid and open clues below."""
    rows = picture(slug)
    w = len(rows[0])
    pad = cell * 2.5
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{pad + w * cell + 6}" height="{len(rows) * cell + 6}">',
           f'<rect width="100%" height="100%" fill="{DARK}"/>',
           f'<rect x="3" y="3" width="{pad + w * cell}" height="{len(rows) * cell}" fill="#fff"/>']
    for y, r in enumerate(rows):
        done = y < solved_rows
        for x, c in enumerate(r):
            fill = ART[c] if done else ("#FFFFFF" if (x + y) % 2 else "#F1F3EA")
            out.append(f'<rect x="{3 + pad + x * cell}" y="{3 + y * cell}" width="{cell + .5}" height="{cell + .5}" fill="{fill}"/>')
        nums = "\u2002".join(map(str, clue(r)))
        out.append(f'<text x="{pad - cell * .25}" y="{3 + (y + .72) * cell}" text-anchor="end" font-size="{cell * .56}" '
                   f'font-weight="800" letter-spacing="{-cell * .01}" fill="{"#9DB09F" if done else INK}">{nums}</text>')
    for x in range(w + 1):
        out.append(f'<rect x="{3 + pad + x * cell - .75}" y="{3 + solved_rows * cell}" width="1.5" height="{(len(rows) - solved_rows) * cell}" fill="#C9D3C6"/>')
    for y in range(solved_rows, len(rows) + 1):
        out.append(f'<rect x="{3 + pad}" y="{3 + y * cell - .75}" width="{w * cell}" height="1.5" fill="#C9D3C6"/>')
    out.append(f'<rect x="{3 + pad}" y="{3 + solved_rows * cell - cell * .09}" width="{w * cell}" height="{cell * .18}" fill="{LIME}"/></svg>')
    return "".join(out)


def track(text):
    """Tight for Latin; Devanagari must keep its joins."""
    return "-.03em" if text.isascii() or max(text) < "\u0900" else "0"


def fit(text, width, largest, weight="Black"):
    """The largest size, up to [largest], at which every line of [text] fits."""
    from PIL import ImageFont
    latin = max(text) < "\u0900"
    face = str(ROOT / f"assets/fonts/SchibstedGrotesk-{weight}.ttf") if latin else r"C:\Windows\Fonts\Nirmala.ttc"
    font = ImageFont.truetype(face, 100)
    widest = max(font.getlength(line) for line in text.split("\n"))
    return min(largest, width / widest * (100 if latin else 88))


def icon(slug, bg, grid, open_rows=0):
    """A 10x10 picture as a store icon, its last rows still unsolved."""
    rows = picture(slug)
    cell, gap = 40, 3
    x0, y0 = (512 - cell * len(rows[0])) / 2, (512 - cell * len(rows)) / 2
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"><rect width="512" height="512" fill="{bg}"/>']
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            fill = grid if c == "." or y >= len(rows) - open_rows else {**ART, **({"k": LIME, "s": "#F0F3E8"} if bg == DARK else {})}[c]
            out.append(f'<rect x="{x0 + x * cell}" y="{y0 + y * cell}" width="{cell - gap}" height="{cell - gap}" fill="{fill}"/>')
    return doc("".join(out) + "</svg>", 512, 512, bg)


def uri(path):
    return "data:image/png;base64," + base64.b64encode(pathlib.Path(path).read_bytes()).decode()


def fonts():
    css = ""
    for w, n in [(700, "Bold"), (800, "ExtraBold"), (900, "Black")]:
        css += f"@font-face{{font-family:SG;font-weight:{w};src:url({(ROOT / f'assets/fonts/SchibstedGrotesk-{n}.ttf').as_uri()})}}"
    return css


def device(src, width, kind, extra=""):
    r = width * (.085 if kind == "phone" else .035)
    b = width * (.022 if kind == "phone" else .025)
    dark = any(k in str(src) for k in ("dark", "home", "midnight", "ember"))
    col = "#F2F4EA" if dark else INK
    f = width * (.036 if kind == "phone" else .018)
    return (f'<div style="position:absolute;width:{width}px;background:#050F0B;padding:{b}px;border-radius:{r + b}px;box-shadow:0 0 0 {max(2, width * .004)}px #35584A;{extra}">'
            f'<img src="{uri(src)}" style="width:100%;display:block;border-radius:{r}px">'
            f'<div style="position:absolute;left:{b + width * .07}px;top:{b + f * .95}px;font:800 {f}px SG;color:{col}">9:41</div></div>')


def page(shot, cap, W, H, kind, caps):
    name, bg, fg, sub, scene = shot
    tall = H / W
    wide = kind == "tablet"
    pad = W * .065
    h1 = W * (.112 if not wide else .092)
    title, text = cap
    h1 = fit(title, W - 2 * pad, h1)
    p = W * (.042 if not wide else .034)
    top = H * .045
    body = (f'<div style="position:absolute;left:{pad}px;right:{pad}px;top:{top}px">'
            f'<div style="font:900 {h1}px/1.04 SG,\'Nirmala UI\';letter-spacing:{track(title)};color:{fg};white-space:pre-line">{html.escape(title)}</div>'
            f'<div style="font:700 {p}px/1.35 SG,\'Nirmala UI\';color:{sub};margin-top:{p * .7}px;max-width:{W * .86}px">{html.escape(text)}</div></div>')
    y = top + h1 * 1.04 * (title.count("\n") + 1) + p * 3.9
    cap_h = 844 / 390 if kind == "phone" else 1112 / 834
    dw = min(W * .84, (H - y) / cap_h * (1.12 if kind == "phone" else 1.0))
    src = lambda s: f"{CAPS}/{kind}-{s}.png"
    if scene == "board":
        rows = 10
        cell = W * (.052 if kind == "phone" else .044)
        art = tile("bestiary/parrot", cell, rows)
        aw = cell * (2.5 + len(picture("bestiary/parrot")[0]))
        ah = cell * len(picture("bestiary/parrot"))
        body += device(src("board"), dw * .92, kind, f"left:{W * .16}px;top:{y + ah * .58}px")
        body += f'<div style="position:absolute;left:{(W - aw) / 2}px;top:{y}px;box-shadow:0 0 0 {W * .012}px {DARK}">{art}</div>'
    elif scene == "themes":
        w = W * (.56 if kind == "phone" else .6)
        body += device(src("theme-blossom"), w, kind, f"left:{W * .02}px;top:{y + H * .13}px")
        body += device(src("theme-ember"), w, kind, f"left:{W * .42}px;top:{y + H * .13}px")
        body += device(src("theme-midnight"), w, kind, f"left:{(W - w) / 2}px;top:{y}px")
    else:
        body += device(src(scene), dw, kind, f"left:{(W - dw * (1.044 if kind == 'phone' else 1.05)) / 2}px;top:{y}px")
    return doc(body, W, H, bg)


def doc(body, W, H, bg):
    return (f'<!doctype html><meta charset="utf-8"><style>{fonts()}*{{box-sizing:content-box;margin:0}}'
            f'body{{width:{W}px;height:{H}px;overflow:hidden;position:relative;background:{bg};font-family:SG,"Nirmala UI"}}'
            f'svg text{{font-family:SG}}</style><body>{body}</body>')


def feature(cap):
    cell = 26 if len(picture("bestiary/parrot")) <= 15 else 22
    art = tile("bestiary/parrot", cell, 10)
    title, text = cap
    size = fit(title, 440, 76)
    small = fit(text, 440, 25, "ExtraBold")
    body = (f'<div style="position:absolute;left:52px;top:0;height:500px;width:460px;display:flex;flex-direction:column;justify-content:center">'
            f'<div style="font:900 30px SG;color:{INK};margin-bottom:20px">Gridwell</div>'
            f'<div style="font:900 {size}px/1.02 SG,\'Nirmala UI\';letter-spacing:{track(title)};color:{INK};white-space:pre-line">{html.escape(title)}</div>'
            f'<div style="font:700 {small}px/1.3 SG,\'Nirmala UI\';color:#2C4A1E;margin-top:18px">{html.escape(text)}</div></div>'
            f'<div style="position:absolute;right:44px;top:50%;transform:translateY(-50%);box-shadow:0 0 0 8px {DARK}">{art}</div>')
    return doc(body, 1024, 500, LIME)


def render(job):
    markup, W, H, out = job
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        f = pathlib.Path(t) / "p.html"
        f.write_text(markup, encoding="utf-8")
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                        "--allow-file-access-from-files", f"--user-data-dir={t}/u", f"--window-size={W},{H}",
                        f"--screenshot={out}", f.as_uri()], check=True, capture_output=True, timeout=90)
    from PIL import Image
    im = Image.open(out).convert("RGB")  # both stores refuse transparency
    assert im.size == (W, H), (out, im.size)
    im.save(out, optimize=True)


if __name__ == "__main__":
    CAPS, OUT = pathlib.Path(sys.argv[1]).resolve().as_posix(), pathlib.Path(sys.argv[2]).resolve()
    captions = json.loads((HERE / "captions.json").read_text(encoding="utf-8"))
    only = [t for t in os.environ.get("TARGETS", "").split(",") if t]
    jobs = []
    for lang in sys.argv[3:] or captions:
        c = captions[lang]
        jobs.append((feature(c["feature"]), 1024, 500, OUT / lang / "feature-graphic.png"))
        for target, (W, H, kind) in TARGETS.items():
            if only and target not in only:
                continue
            if lang != "en-US" and target not in ("play-phone", "iphone-6.3"):
                continue  # other sizes fall back to English
            for shot in SHOTS:
                jobs.append((page(shot, c[shot[0]], W, H, kind, c), W, H, OUT / lang / target / f"{shot[0]}.png"))
    jobs.append((icon("bestiary/fox", DARK, "#12291F"), 512, 512, OUT / "icon-tests/fox-dark.png"))
    jobs.append((icon("bestiary/fox", LIME, "#B2DF55"), 512, 512, OUT / "icon-tests/fox-lime.png"))
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(render, jobs))
    print(len(jobs), "images")
