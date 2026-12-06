# -*- coding: utf-8 -*-
"""生成智云互联 PWA 应用图标（品牌青蓝 + 白色车形）"""
from PIL import Image, ImageDraw
import os

OUT = r'F:\DeepSeek工作区\zhiyun\iOS工程\ZhiyunRedesign\web\icons'
os.makedirs(OUT, exist_ok=True)

def make_icon(size, path):
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 青蓝渐变背景（用径向近似：多层同心）
    cx = cy = size / 2
    steps = size // 2
    for i in range(steps, 0, -1):
        t = i / steps
        # 从 #00DCF0 到 #046098
        r = int(0x00 + (0x04 - 0x00) * (1 - t))
        g = int(0xDC + (0x60 - 0xDC) * (1 - t))
        b = int(0xF0 + (0x98 - 0xF0) * (1 - t))
        d.ellipse([cx - i, cy - i, cx + i, cy + i], fill=(r, g, b, 255))
    # 圆角裁切
    mask = Image.new('L', (size, size), 0)
    md = ImageDraw.Draw(mask)
    radius = size * 0.22
    md.rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=255)
    img.putalpha(mask)
    # 白色车形（简化俯视轮廓）
    s = size
    body = [
        (0.18*s, 0.62*s), (0.22*s, 0.44*s), (0.26*s, 0.40*s), (0.32*s, 0.40*s),
        (0.36*s, 0.26*s), (0.64*s, 0.26*s), (0.68*s, 0.40*s), (0.74*s, 0.40*s),
        (0.78*s, 0.44*s), (0.82*s, 0.62*s), (0.86*s, 0.66*s), (0.80*s, 0.68*s),
        (0.74*s, 0.68*s), (0.72*s, 0.62*s), (0.28*s, 0.62*s), (0.26*s, 0.68*s),
        (0.20*s, 0.68*s), (0.14*s, 0.66*s),
    ]
    d = ImageDraw.Draw(img)
    d.polygon(body, fill=(255, 255, 255, 255))
    # 车窗
    d.polygon([(0.40*s, 0.40*s), (0.42*s, 0.32*s), (0.58*s, 0.32*s), (0.60*s, 0.40*s)],
              fill=(4, 96, 152, 255))
    # 车轮
    for wx in (0.30*s, 0.70*s):
        d.ellipse([wx - 0.06*s, 0.62*s, wx + 0.06*s, 0.74*s], fill=(255, 255, 255, 255))
    img.save(path)
    print(f'{os.path.basename(path)}: {size}x{size}')

make_icon(512, os.path.join(OUT, 'icon-512.png'))
make_icon(192, os.path.join(OUT, 'icon-192.png'))
make_icon(180, os.path.join(OUT, 'apple-touch-icon.png'))
print('done')
