"""Puts small copies of all pictures on one sheet and prints it as text, for those who can read the log but not download files."""
import base64, io, pathlib, sys
from PIL import Image

files = sorted(p for p in pathlib.Path(sys.argv[1]).rglob('*') if p.suffix in ('.png', '.jpg', '.heic') and p.stat().st_size > 5000)[:24]
cells = []
for f in files:
    try: one = Image.open(f).convert('RGB')
    except Exception as e: print(f.name, e); continue
    one.thumbnail((230, 420))
    cells.append(one)
    print(len(cells), f.name)
if cells:
    sheet = Image.new('RGB', (240 * min(8, len(cells)), 430 * ((len(cells) + 7) // 8)), 'grey')
    for i, one in enumerate(cells): sheet.paste(one, (240 * (i % 8), 430 * (i // 8)))
    out = io.BytesIO()
    sheet.save(out, 'JPEG', quality=60)
    text = base64.b64encode(out.getvalue()).decode()
    for i in range(0, len(text), 4000): print('SHEET', text[i:i + 4000])
