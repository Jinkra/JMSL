"""把管理面板打包成一个可以直接双击打开的预览页（假数据）：python3 preview/build.py"""
import base64
import sys
from pathlib import Path

here = Path(__file__).parent
# 定制版：python3 preview/build.py 定制文件夹 输出文件夹，里面有的文件优先用
over = Path(sys.argv[1]) if len(sys.argv) > 1 else None; to = Path(sys.argv[2]) if len(sys.argv) > 2 else here.parent
web = here.parent / 'resources' / 'web'
pick = lambda n: over / 'resources/web' / n if over and (over / 'resources/web' / n).exists() else web / n
read = lambda p: p.read_text(encoding='utf-8')
logo = 'data:image/png;base64,' + base64.b64encode(pick('logo.png').read_bytes()).decode()
for name, flag in ('管理面板预览.html', ''), ('管理面板预览（多个子服）.html', '<script>window.PREVIEW_MULTI = true</script>\n'):
    page = (read(web / 'index.html')
            .replace('<link rel="stylesheet" href="style.css">', '<style>' + read(web / 'style.css') + '</style>')
            .replace('<script src="brand.js"></script>', '<script>' + read(pick('brand.js')) + '</script>')
            .replace('<script src="app.js"></script>', flag + '<script>' + read(here / 'mock.js') + '</script>\n<script>' + read(web / 'app.js') + '</script>')
            .replace("'logo.png'", f"'{logo}'").replace('"logo.png"', f'"{logo}"'))
    out = to / name
    out.write_text(page, encoding='utf-8')
    print(out, len(page) // 1024, 'KB')
