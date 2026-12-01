#!/usr/bin/env python3
"""ゆうやけ釣りポーカーのアイコン（1024×1024、透過なし）：夕焼けの湖と、木の札に描いた金のコイ。
使い方: python3 scripts/make-icon-fish.py（Pillow が要る）"""
from PIL import Image, ImageDraw
import math

S = 1024
img = Image.new('RGB', (S, S))
d = ImageDraw.Draw(img)
top, mid, low = (46, 33, 82), (181, 72, 122), (245, 142, 74)
hz = int(S * 0.5)
for y in range(hz):
    t = y / hz
    a, b, k = (top, mid, t / 0.6) if t < 0.6 else (mid, low, (t - 0.6) / 0.4)
    d.line([(0, y), (S, y)], fill=tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3)))
# 夕日
cx, cy, r = int(S * 0.7), hz - 40, 150
glow = Image.new('RGBA', (S, S), (0, 0, 0, 0))
g = ImageDraw.Draw(glow)
for k in range(40, 0, -1):
    rr = r + k * 5
    g.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=(255, 200, 120, 6))
img.paste(glow, (0, 0), glow)
d = ImageDraw.Draw(img)
d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 214, 128))
# 山
d.polygon([(0, hz), (0, hz - 90), (180, hz - 150), (360, hz - 70), (520, hz - 120), (700, hz - 60), (S, hz - 110), (S, hz)], fill=(58, 35, 70))
# 湖
for y in range(hz, S):
    t = (y - hz) / (S - hz)
    a, b = (107, 63, 120), (31, 37, 80)
    d.line([(0, y), (S, y)], fill=tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)))
for k in range(8):
    y = hz + 20 + k * 34
    ln = 260 - k * 22
    d.line([(cx - ln // 2, y), (cx + ln // 2, y)], fill=(255, 224, 163), width=10)
# 木の札（少し傾ける）
card = Image.new('RGBA', (480, 640), (0, 0, 0, 0))
c = ImageDraw.Draw(card)
c.rounded_rectangle([8, 8, 472, 632], radius=48, fill=(242, 221, 180), outline=(43, 26, 18), width=14)
for k in range(5):
    y = 120 + k * 100
    c.arc([30, y - 30, 450, y + 50], 200, 340, fill=(201, 154, 98), width=4)
# 金のコイ
body = [(70, 330)]
for i in range(0, 41):
    t = i / 40
    x = 70 + 270 * t
    body.append((x, 330 - math.sin(math.pi * t) * 120))
for i in range(40, -1, -1):
    t = i / 40
    x = 70 + 270 * t
    body.append((x, 330 + math.sin(math.pi * t) * 120))
c.polygon([(320, 330), (430, 230), (405, 330), (430, 430)], fill=(214, 149, 27), outline=(43, 26, 18), width=12)
c.polygon(body, fill=(214, 149, 27), outline=(43, 26, 18), width=14)
for row in range(3):
    for col in range(4):
        x = 150 + col * 45 + (row % 2) * 22
        y = 270 + row * 55
        c.arc([x - 26, y - 26, x + 26, y + 26], -60, 60, fill=(43, 26, 18), width=6)
c.ellipse([105, 290, 145, 330], fill=(242, 221, 180), outline=(43, 26, 18), width=8)
c.ellipse([118, 303, 134, 319], fill=(43, 26, 18))
# 角の数字（9）を太い線で
c.text((40, 20), '9', fill=(214, 149, 27))
d9 = ImageDraw.Draw(card)
d9.ellipse([44, 30, 134, 120], outline=(214, 149, 27), width=22)
d9.line([(128, 80), (110, 190)], fill=(214, 149, 27), width=22)
card = card.rotate(-8, resample=Image.BICUBIC, expand=True)
img.paste(card, ((S - card.width) // 2 - 40, int(S * 0.3)), card)
img.save('App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png')
print('ok')
