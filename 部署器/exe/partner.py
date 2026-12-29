# 画定制版的标志：JMSL 的 J × SLATT 的方块，两个用同一套光影。SLATT 的线条来自旁边的 slatt.png
# 生成 ..\pair-dark.png 和 ..\pair-light.png（左上角，深浅色各一张）、..\logo.png（窗口图标）、..\tray.png（右下角）、
# JMSL.ico、README 用的图，并把控制面板 brand.js 里的图一起换掉。用法：python partner.py（要装 pillow）
import base64
import math
import os
import re
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
# 每种颜色按 顶面、左面、右面 三个亮度写
GOLD = ('#FFE07A', '#FFC83D', '#D0951A')
TONES = {'dark': ('#FFFFFF', '#EDE8DA', '#B4AD9B'), 'light': ('#59625F', '#363D3B', '#1B201E')}
CROSS = {'dark': '#8D9793', 'light': '#66706C'}
CELLS = ((0, 0), (1, 0), (2, 0), (2, 1), (2, 2), (2, 3))
BIG = 1600


def fit(im, height):
    return im.resize((round(im.width * height / im.height), height), Image.LANCZOS)


# J：六个方块，加上搭在左边的金色方块
def letter(tone):
    k, c = 400, math.cos(math.pi / 6)
    at = lambda x, y, z: ((x - y) * c * k, ((x + y) / 2 - z) * k)
    faces = []
    for x, y, z, tones in [(x, 0, z, tone) for x, z in CELLS] + [(-.12, .12, 1.42, GOLD)]:
        a, b, h = x + 1, y + 1, z + 1
        for f, color in zip((((x, y, h), (a, y, h), (a, b, h), (x, b, h)), ((x, b, z), (a, b, z), (a, b, h), (x, b, h)), ((a, y, z), (a, b, z), (a, b, h), (a, y, h))), tones):
            faces.append(([at(*p) for p in f], color))
    xs, ys = [p[0] for f, _ in faces for p in f], [p[1] for f, _ in faces for p in f]
    im = Image.new('RGBA', (math.ceil(max(xs) - min(xs)) + 4, math.ceil(max(ys) - min(ys)) + 4))
    d = ImageDraw.Draw(im)
    for f, color in faces:
        d.polygon([(x - min(xs) + 2, y - min(ys) + 2) for x, y in f], fill=color, outline=color, width=2)
    return im


# SLATT 的方块：线条不变，按顶面和左右两面上色
def cube(tone):
    a = Image.open(os.path.join(HERE, 'slatt.png')).convert('RGBA').getchannel('A')
    a = fit(a.crop(a.getbbox()), BIG).filter(ImageFilter.GaussianBlur(5)).point(lambda v: max(0, min(255, (v - 128) * 6 + 128)))
    w, h, m = a.width, a.height, a.width / 2
    im = Image.new('RGBA', a.size, tone[1])
    d = ImageDraw.Draw(im)
    d.rectangle((m, 0, w, h), fill=tone[2])
    d.polygon([(0, 0), (w, 0), (w, h * .225), (m, h * .475), (0, h * .225)], fill=tone[0])
    im.putalpha(a)
    return im


# 并排：J、细的乘号、方块。cross 为空时不画乘号
def pair(name, height, cross=True):
    n = 1000
    j, s = fit(letter(TONES[name]), n), fit(cube(TONES[name]), 860)
    gap, arm = (250, 95) if cross else (90, 0)
    im = Image.new('RGBA', (j.width + gap * 2 + arm * 2 + s.width if cross else j.width + gap + s.width, n))
    im.alpha_composite(j)
    im.alpha_composite(s, (im.width - s.width, (n - s.height) // 2 + 20))
    if cross:
        d, x, y = ImageDraw.Draw(im), j.width + gap + arm, n // 2 + 20
        for q in ((x - arm, y - arm, x + arm, y + arm), (x - arm, y + arm, x + arm, y - arm)):
            d.line(q, fill=CROSS[name], width=30)
    return fit(im, height)


# 程序图标：深色圆角底。小尺寸看不清乘号就不画，再小只留 J
def logo(size):
    n = 1024
    im = Image.new('RGBA', (n, n))
    ImageDraw.Draw(im).rounded_rectangle((16, 16, n - 16, n - 16), 224, fill='#1D2321', outline='#3A4340', width=10)
    part = pair('dark', 1000) if size > 64 else pair('dark', 1000, False) if size > 24 else letter(TONES['dark'])
    k = min(800 / part.width, 720 / part.height)
    part = part.resize((round(part.width * k), round(part.height * k)), Image.LANCZOS)
    im.alpha_composite(part, ((n - part.width) // 2, (n - part.height) // 2))
    return im.resize((size, size), Image.LANCZOS)


if __name__ == '__main__':
    deploy, web, images = os.path.join(ROOT, '部署器'), os.path.join(ROOT, '控制台', 'resources', 'web'), os.path.join(ROOT, 'images')
    urls = {}
    for name in TONES:
        path = os.path.join(deploy, f'pair-{name}.png')
        pair(name, 168).save(path, optimize=True)
        pair(name, 320).save(os.path.join(images, f'pair-{name}.png'), optimize=True)
        with open(path, 'rb') as f:
            urls[name] = 'data:image/png;base64,' + base64.b64encode(f.read()).decode()
    path = os.path.join(web, 'brand.js')
    with open(path, encoding='utf-8', newline='') as f:
        text = f.read()
    text, n = re.subn(r"  partner: .*", lambda _: f"  partner: {{ dark: '{urls['dark']}', light: '{urls['light']}' }},", text)
    assert n == 1
    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(text)
    logo(256).save(os.path.join(deploy, 'logo.png'), optimize=True)
    logo(32).save(os.path.join(deploy, 'tray.png'))
    logo(256).save(os.path.join(web, 'logo.png'), optimize=True)
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    icons = [logo(s) for s in sizes]
    icons[-1].save(os.path.join(HERE, 'JMSL.ico'), sizes=[(s, s) for s in sizes], append_images=icons[:-1])
