"""把管理面板打包成一个可以直接双击打开的预览页（假数据）：python3 preview/build.py"""
import base64
from pathlib import Path

here = Path(__file__).parent
web = here.parent / 'resources' / 'web'
read = lambda p: p.read_text(encoding='utf-8')
logo = 'data:image/png;base64,' + base64.b64encode((web / 'logo.png').read_bytes()).decode()
for name, flag in ('管理面板预览.html', ''), ('管理面板预览（多个子服）.html', '<script>window.PREVIEW_MULTI = true</script>\n'):
    page = (read(web / 'index.html')
            .replace('<link rel="stylesheet" href="style.css">', '<style>' + read(web / 'style.css') + '</style>')
            .replace('<script src="app.js"></script>', flag + '<script>' + read(here / 'mock.js') + '</script>\n<script>' + read(web / 'app.js') + '</script>')
            .replace("'logo.png'", f"'{logo}'").replace('"logo.png"', f'"{logo}"'))
    out = here.parent / name
    out.write_text(page, encoding='utf-8')
    print(out, len(page) // 1024, 'KB')
