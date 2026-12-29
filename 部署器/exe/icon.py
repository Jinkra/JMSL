# 画标志：方块搭成的 J，金色方块正要放进来。没有底板，深色和浅色背景都能用。改标志只改这里
# 生成 ..\logo.png（界面）、..\tray.png（右下角）、JMSL.ico（exe 和任务栏）、控制面板和 README 用的图
# 用法：python icon.py（要装 pillow）
import math
import os
from PIL import Image, ImageChops, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
# 每组依次是顶面、左面、右面
CREAM = ('#FFFFFF', '#F0EBDD', '#B9B2A0')
GOLD = ('#FFE58A', '#FFC93C', '#C98F12')
EDGE = '#171614'
N = 1024


def cubes(cells, pad):
    def at(x, y, z):
        return (x - y) * math.cos(math.pi / 6), (x + y) * 0.5 - z
    faces = []
    for x, y, z, s, colors in cells:
        a, b, c = x + s, y + s, z + s
        shape = [((x, y, c), (a, y, c), (a, b, c), (x, b, c)), ((x, b, z), (a, b, z), (a, b, c), (x, b, c)), ((a, y, z), (a, b, z), (a, b, c), (a, y, c))]
        faces.append((x + y + z, [[at(*p) for p in f] for f in shape], colors))
    points = [p for _, shape, _ in faces for f in shape for p in f]
    left, right = min(p[0] for p in points), max(p[0] for p in points)
    top, bottom = min(p[1] for p in points), max(p[1] for p in points)
    k = (N - 2 * pad) / max(right - left, bottom - top)
    dx, dy = (N - k * (right + left)) / 2, (N - k * (bottom + top)) / 2
    im = Image.new('RGBA', (N, N))
    d = ImageDraw.Draw(im)
    for _, shape, colors in sorted(faces, key=lambda f: f[0]):
        for f, color in zip(shape, colors):
            d.polygon([(dx + k * x, dy + k * y) for x, y in f], fill=color, outline=color, width=2)
    return im


# 沿外形描一圈深色，浅色任务栏上才看得清
def outline(im, r):
    alpha, grown = im.getchannel('A'), Image.new('L', im.size)
    for part, turns in ((1, 64), (0.5, 24)):
        for i in range(turns):
            t = 2 * math.pi * i / turns
            grown = ImageChops.lighter(grown, ImageChops.offset(alpha, round(r * part * math.cos(t)), round(r * part * math.sin(t))))
    out = Image.new('RGBA', im.size, EDGE)
    out.putalpha(grown)
    out.alpha_composite(im)
    return out


def logo(size):
    edge = 58 if size <= 24 else 46 if size <= 48 else 34
    letter = [(x, 0, z, 1, CREAM) for x, z in ((0, 0), (1, 0), (2, 0), (2, 1), (2, 2), (2, 3))]
    im = outline(cubes(letter + [(-0.12, 0.12, 1.42, 1, GOLD)], edge + 6), edge)
    return im.resize((size, size), Image.LANCZOS)


if __name__ == '__main__':
    root = os.path.join(HERE, '..', '..')
    logo(256).save(os.path.join(root, '部署器', 'logo.png'))
    logo(32).save(os.path.join(root, '部署器', 'tray.png'))
    logo(256).save(os.path.join(root, '控制台', 'resources', 'web', 'logo.png'))
    logo(512).save(os.path.join(root, 'images', 'icon.png'))
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    icons = [logo(s) for s in sizes]
    icons[-1].save(os.path.join(HERE, 'JMSL.ico'), sizes=[(s, s) for s in sizes], append_images=icons[:-1])
