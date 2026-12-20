#!/usr/bin/env python3
"""Render docs/screenshots/*.png from captured real Kiwii output.

Pipeline (the build machine has no GUI terminal to photograph):
  pwsh -File tools/capture_screenshots.ps1 -OutFile /tmp/kiwii-shots.json
  python3 tools/make_screenshots.py /tmp/kiwii-shots.json

The JSON holds verbatim output text plus the Write-Host foreground /
background colors from that run; this script only draws it in a
terminal-style window. The kiwi emoji is drawn as a small kiwi slice
because the monospace font has no color emoji.
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"
FONT_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"
SIZE = 21
LINE_H = 36
PAD = 26
TITLE_H = 44
BG = (13, 17, 23)
TITLE_BG = (22, 27, 34)
DEFAULT_FG = (230, 230, 230)

# Windows Terminal "Campbell" values for the 16 console colors.
COLORS = {
    "Black": (12, 12, 12), "DarkBlue": (0, 55, 218),
    "DarkGreen": (19, 161, 14), "DarkCyan": (58, 150, 221),
    "DarkRed": (197, 15, 31), "DarkMagenta": (136, 23, 152),
    "DarkYellow": (193, 156, 0), "Gray": (204, 204, 204),
    "DarkGray": (118, 118, 118), "Blue": (59, 120, 255),
    "Green": (22, 198, 12), "Cyan": (97, 214, 214),
    "Red": (231, 72, 86), "Magenta": (180, 0, 158),
    "Yellow": (249, 241, 165), "White": (242, 242, 242),
}


def to_lines(fragments):
    lines, current = [], []
    for frag in fragments:
        text = frag["t"] or ""
        parts = text.split("\n")
        for i, part in enumerate(parts):
            if part:
                current.append((part, frag.get("fg", ""), frag.get("bg", "")))
            if i < len(parts) - 1:
                lines.append(current)
                current = []
        if frag.get("nl"):
            lines.append(current)
            current = []
    if current:
        lines.append(current)
    while lines and not lines[-1]:
        lines.pop()
    return lines


def text_width(text, char_w):
    # The kiwi emoji occupies two terminal cells.
    return sum(2 if ch == "🥝" else 1 for ch in text) * char_w


def draw_kiwi(draw, x, y, char_w):
    """Draw a tiny kiwi slice in a two-cell-wide box."""
    w, h = char_w * 2 - 2, LINE_H - 6
    box = [x + 2, y + 3, x + 2 + w, y + 3 + h]
    draw.ellipse(box, fill=(107, 74, 47))                       # skin
    inner = [box[0] + 3, box[1] + 3, box[2] - 3, box[3] - 3]
    draw.ellipse(inner, fill=(140, 205, 70))                    # flesh
    cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
    draw.ellipse([cx - 5, cy - 4, cx + 5, cy + 4], fill=(226, 240, 190))
    for dx, dy in [(-9, -5), (9, -5), (-10, 4), (10, 4), (0, -8), (0, 8)]:
        draw.ellipse([cx + dx - 1.5, cy + dy - 1.5, cx + dx + 1.5, cy + dy + 1.5],
                     fill=(40, 40, 30))


def render(name, fragments, title):
    font = ImageFont.truetype(FONT_PATH, SIZE)
    bold = ImageFont.truetype(FONT_BOLD, SIZE)
    char_w = font.getlength("M")
    lines = to_lines(fragments)
    width = int(max(text_width("".join(t for t, _, _ in line), char_w)
                    for line in lines) + PAD * 2)
    height = TITLE_H + PAD + len(lines) * LINE_H + PAD
    img = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(img)

    draw.rectangle([0, 0, width, TITLE_H], fill=TITLE_BG)
    for i, color in enumerate([(255, 95, 86), (255, 189, 46), (39, 201, 63)]):
        cx = 22 + i * 24
        draw.ellipse([cx - 7, TITLE_H // 2 - 7, cx + 7, TITLE_H // 2 + 7], fill=color)
    draw.text((100, TITLE_H // 2 - SIZE // 2), title, font=font, fill=(180, 190, 200))

    y = TITLE_H + PAD
    for line in lines:
        x = PAD
        for text, fg, bg in line:
            fg_rgb = COLORS.get(fg, DEFAULT_FG)
            segments = text.split("🥝")
            for i, segment in enumerate(segments):
                if i > 0:
                    if bg in COLORS:
                        draw.rectangle([x, y, x + char_w * 2, y + LINE_H],
                                       fill=COLORS[bg])
                    draw_kiwi(draw, x, y, char_w)
                    x += char_w * 2
                if segment:
                    seg_w = text_width(segment, char_w)
                    if bg in COLORS:
                        draw.rectangle([x, y, x + seg_w, y + LINE_H], fill=COLORS[bg])
                    draw.text((x, y + 3), segment, font=font, fill=fg_rgb)
                    x += seg_w
        y += LINE_H

    out = ROOT / "docs" / "screenshots" / f"{name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print(f"{out}  {width}x{height}  {len(lines)} lines")


def main():
    source = Path(sys.argv[1] if len(sys.argv) > 1 else "/tmp/kiwii-shots.json")
    shots = json.loads(source.read_text(encoding="utf-8-sig"))
    render("banner-themes", shots["banner-themes"], "PowerShell - Kiwii 2.0.0")
    render("prompts", shots["prompts"], "PowerShell - Kiwii prompt styles")


if __name__ == "__main__":
    main()
