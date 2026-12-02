"""
Wrap recorded frames in fake macOS window chrome and write demo.gif.

Usage: python compose.py <frames_dir> <out.gif> [out_width] [speed]

speed divides every recorded frame delay (default 2, i.e. 2x playback).
"""
import json
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

FRAMES = sys.argv[1]
OUT = sys.argv[2]
OUT_W = int(sys.argv[3]) if len(sys.argv) > 3 else 800
SPEED = float(sys.argv[4]) if len(sys.argv) > 4 else 2.0

frames = json.load(open(os.path.join(FRAMES, "frames.json")))
cw, ch = Image.open(frames[0]["path"]).size

BAR = 34
TOOL = 36
PAD = 28
CANVAS = (cw + 2 * PAD, ch + BAR + TOOL + 2 * PAD)


def font(size):
    for f in ["/System/Library/Fonts/SFNS.ttf",
              "/System/Library/Fonts/Helvetica.ttc",
              "/Library/Fonts/Arial.ttf"]:
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def shadow_base(box):
    base = Image.new("RGB", CANVAS, (250, 250, 251))
    sh = Image.new("L", CANVAS, 0)
    d = ImageDraw.Draw(sh)
    x0, y0, x1, y1 = box
    d.rounded_rectangle((x0, y0 + 8, x1, y1 + 8), 10, fill=90)
    sh = sh.filter(ImageFilter.GaussianBlur(14))
    base.paste((175, 178, 185), (0, 0), sh)
    return base


def lights(d, x, y):
    for i, c in enumerate([(255, 95, 87), (254, 188, 46), (40, 200, 64)]):
        cx = x + i * 20
        d.ellipse((cx - 6, y - 6, cx + 6, y + 6), fill=c)


def browser_template():
    box = (PAD, PAD, PAD + cw, PAD + BAR + TOOL + ch)
    img = shadow_base(box)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(box, 10, fill=(222, 223, 226))
    d.rectangle((PAD, PAD + BAR, PAD + cw, PAD + BAR + TOOL), fill=(246, 246, 247))
    lights(d, PAD + 20, PAD + BAR // 2)
    tx = PAD + 90
    d.rounded_rectangle((tx, PAD + 6, tx + 230, PAD + BAR + 6), 8, fill=(246, 246, 247))
    d.ellipse((tx + 12, PAD + 14, tx + 26, PAD + 28), fill=(44, 62, 80))
    d.text((tx + 34, PAD + 12), "data.table", fill=(40, 40, 40), font=font(14))
    d.text((tx + 210, PAD + 11), "×", fill=(120, 120, 120), font=font(15))
    d.text((tx + 246, PAD + 9), "+", fill=(110, 110, 110), font=font(18))
    y = PAD + BAR + TOOL // 2
    f = font(16)
    for i, g in enumerate(["←", "→", "↻"]):
        d.text((PAD + 16 + i * 28, y - 11), g, fill=(110, 110, 110), font=f)
    d.rounded_rectangle((PAD + 110, y - 13, PAD + cw - 20, y + 13), 13,
                        fill=(232, 233, 236))
    d.text((PAD + 128, y - 9), "file:///var/folders/xx/T/Rtmp4a9QkL/data.table1c2f6e0a3b.html",
           fill=(90, 90, 90), font=font(13))
    return img, (PAD, PAD + BAR + TOOL)


def terminal_template():
    tw, th = int(cw * 0.78), int(ch * 0.62)
    x0 = (CANVAS[0] - tw) // 2
    y0 = (CANVAS[1] - th - BAR) // 2
    box = (x0, y0, x0 + tw, y0 + BAR + th)
    img = shadow_base(box)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(box, 10, fill=(28, 32, 48))
    d.rounded_rectangle((x0, y0, x0 + tw, y0 + BAR + 10), 10, fill=(56, 58, 66))
    d.rectangle((x0, y0 + BAR, x0 + tw, y0 + BAR + 10), fill=(28, 32, 48))
    lights(d, x0 + 20, y0 + BAR // 2)
    d.text((x0 + tw // 2 - 12, y0 + 9), "R", fill=(200, 200, 205), font=font(14))
    return img, (x0, y0 + BAR), (tw, th)


btpl, bpos = browser_template()
ttpl, tpos, tsize = terminal_template()

scale = OUT_W / CANVAS[0]
out_size = (OUT_W, round(CANVAS[1] * scale))
tmp = os.path.join(FRAMES, "composed")
os.makedirs(tmp, exist_ok=True)

paths = []
args = ["magick"]
for i, fr in enumerate(frames):
    src = Image.open(fr["path"]).convert("RGB")
    if fr["kind"] == "term":
        img = ttpl.copy()
        img.paste(src.crop((0, 0) + tsize), tpos)
    else:
        img = btpl.copy()
        img.paste(src, bpos)
    img = img.resize(out_size, Image.LANCZOS)
    p = os.path.join(tmp, "c_%04d.png" % i)
    img.save(p)
    paths.append(p)
    delay = max(2, round(fr["delay"] / SPEED))
    args += ["-delay", str(delay), p]

# One shared palette for every frame. Quantizing each frame separately and
# then optimizing transparency corrupts frame disposal in the output.
palette = os.path.join(tmp, "palette.png")
subprocess.run(["magick"] + paths[7::8] + [
    "-append", "-dither", "None", "-colors", "128", "-unique-colors", palette
], check=True)

args += ["-dither", "None", "-remap", palette, "-fuzz", "2%",
         "-layers", "Optimize", "-loop", "0", OUT]
subprocess.run(args, check=True)
print(OUT, os.path.getsize(OUT) // 1024, "KB", out_size)
