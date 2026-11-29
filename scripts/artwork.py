#!/usr/bin/env python3
import sys
from pathlib import Path
from PIL import Image, ImageDraw

source, destination = map(Path, sys.argv[1:])
destination.mkdir(parents=True, exist_ok=True)
mascot = Image.open(source).convert("RGBA")
for name, bg, stripe in (("midnight", "#151518", "#222226"),
                         ("pearl", "#e6e1db", "#d2ccc7")):
    canvas = Image.new("RGB", (1920, 1080), bg)
    draw = ImageDraw.Draw(canvas)
    for y in range(750, 1080, 64):
        draw.polygon([(0, y), (570, y + 250), (496, y + 250), (0, y + 32)], fill=stripe)
        draw.polygon([(1920, y), (1350, y + 250), (1424, y + 250), (1920, y + 32)], fill=stripe)
    mark = mascot.resize((534, 534), Image.Resampling.LANCZOS)
    canvas.paste(mark, (693, 273), mark)
    canvas.save(destination / f"{name}.png")
# Alternate wallpaper with broad monochrome bands and a quiet center for the mascot.
stripes = Image.new("RGB", (1920, 1080), "#18181b")
draw = ImageDraw.Draw(stripes)
for y in range(0, 1080, 144):
    draw.rectangle((0, y, 1920, y + 65), fill="#eae7e3")
draw.rounded_rectangle((624, 112, 1296, 968), radius=64, fill="#18181b",
                       outline="#67666b", width=3)
mark = mascot.resize((590, 590), Image.Resampling.LANCZOS)
stripes.paste(mark, (665, 237), mark)
draw.line((880, 859, 1040, 859), fill="#f7adca", width=4)
stripes.save(destination / "stripes.png")
mascot.resize((260, 260), Image.Resampling.LANCZOS).save(destination / "mascot.png")
