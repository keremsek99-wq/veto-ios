"""Builds 1320x2868 App Store screenshots from the CI simulator captures.

Usage: python3 store/compose.py <folder with ci-screenshots/full PNGs>
The 6.3-inch set App Store Connect requires is these, resized to 1206x2622.
"""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent

W, H = 1320, 2868
FONTS = ROOT / 'Veto' / 'Resources' / 'Fonts'
SHOTS = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / 'store' / 'raw'
OUT = ROOT / 'store' / 'screens'
OUT.mkdir(exist_ok=True)

head_font = ImageFont.truetype(str(FONTS / 'Unbounded-Bold.ttf'), 100)
sub_font = ImageFont.truetype(str(FONTS / 'InstrumentSerif-Italic.ttf'), 66)
tag_font = ImageFont.truetype(str(FONTS / 'JetBrainsMonoRoman-Bold.ttf'), 34)

def wrap(draw, text, font, width):
    words, lines, line = text.split(), [], ''
    for w in words:
        test = (line + ' ' + w).strip()
        if draw.textlength(test, font=font) <= width:
            line = test
        else:
            lines.append(line)
            line = w
    lines.append(line)
    return lines

def rounded(im, radius):
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.size[0] - 1, im.size[1] - 1), radius, fill=255)
    out = Image.new('RGBA', im.size)
    out.paste(im, (0, 0), mask)
    return out

def frame(name, shot, bg, ink, sub_ink, tag, tag_ink, head, sub, glow):
    canvas = Image.new('RGB', (W, H), bg)
    d = ImageDraw.Draw(canvas)
    x = 100
    y = 150
    d.text((x, y), tag.upper(), font=tag_font, fill=tag_ink, spacing=0)
    y += 80
    for line in wrap(d, head, head_font, W - 2 * x):
        d.text((x, y), line, font=head_font, fill=ink)
        y += 118
    y += 22
    for line in wrap(d, sub, sub_font, W - 2 * x):
        d.text((x, y), line, font=sub_font, fill=sub_ink)
        y += 76
    # Device
    screen_w = 980
    src = Image.open(SHOTS / shot).convert('RGB')
    screen_h = round(src.height * screen_w / src.width)
    screen = rounded(src.resize((screen_w, screen_h), Image.LANCZOS), 112)
    bezel = 22
    dev_w, dev_h = screen_w + 2 * bezel, screen_h + 2 * bezel
    dev_x = (W - dev_w) // 2
    dev_y = 840  # same for every frame so the set lines up
    # Glow
    g = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(g).rounded_rectangle((dev_x + 40, dev_y + 80, dev_x + dev_w - 40, dev_y + dev_h), 140, fill=glow)
    g = g.filter(ImageFilter.GaussianBlur(70))
    canvas.paste(g, (0, 0), g)
    body = Image.new('RGBA', (dev_w, dev_h), (0, 0, 0, 0))
    ImageDraw.Draw(body).rounded_rectangle((0, 0, dev_w - 1, dev_h - 1), 134, fill=(34, 37, 46, 255))
    body.paste(screen, (bezel, bezel), screen)
    canvas.paste(body, (dev_x, dev_y), body)
    canvas.save(OUT / name, optimize=True)
    return canvas

DARK, ORANGE, CREAM, CYAN = '#07080B', '#FF5B2E', '#F1EDE4', '#3CC8F5'
INK, PAPERINK = '#F1EDE4', '#0A0B0F'

frames = [
    ('01-catch.png', '04-drill.png', DARK, INK, '#A3A7B3', 'Daily VETO', ORANGE,
     'Catch what the machine got wrong.', 'Five AI-made cards a day. Most hide one planted flaw.', (60, 200, 245, 70)),
    ('02-veto.png', '05-reveal.png', ORANGE, PAPERINK, '#1A1B20', 'Swipe · point · bet', PAPERINK,
     'Your job is the veto.', 'Stop it or let it ship. Then see what was planted, and why.', (10, 11, 15, 110)),
    ('03-score.png', '08-score-pro.png', CREAM, PAPERINK, '#4B4C53', 'Veto Score', '#B8320C',
     'A score that proves it.', 'Your blind spots, your calibration, your tier.', (10, 11, 15, 70)),
    ('04-share.png', '06-result.png', DARK, INK, '#A3A7B3', 'Share card', ORANGE,
     'Share the result. Never the answers.', 'Five squares, one verdict, a new set at midnight.', (255, 91, 46, 60)),
    ('05-practice.png', '09-practice-pro.png', CYAN, PAPERINK, '#0E3442', 'VETO Pro', PAPERINK,
     'Practice where you slip.', 'Rounds aimed at the flaw types that get past you.', (10, 11, 15, 90)),
    ('06-free.png', '03-today.png', DARK, INK, '#A3A7B3', 'Free every day', ORANGE,
     'Five cards. Four minutes.', 'No account. Your answers stay on your phone.', (60, 200, 245, 60)),
]
for f in frames:
    frame(*f)
    print(f[0], (OUT / f[0]).stat().st_size // 1024, 'KB')
