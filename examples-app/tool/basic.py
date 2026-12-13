"""Copy the original StoreMapPage inputs without geocoding or deduplication."""
from pathlib import Path
import json, re, shutil
src = Path('../../android-sdk/example-app/src/main')
data = (src/'java/com/mapconductor/example/pages/map/basic/DemoData.kt').read_text()
rows = []
for block in data.split('MarkerState(')[1:]:
    row = {key:json.loads(value) for key,value in re.findall(
        r'^\s*(latitude|longitude|name|address|instore|driveThrough|onlyReserved|store)\s*=\s*("[^"]*"|true|false|-?[0-9.]+),', block, re.M)}
    if len(row)!=8:
        raise ValueError(block)
    rows.append(row)
if len(rows)!=25:
    raise ValueError("Check DemoData.kt for changes")
for name in {row['store'] for row in rows}|{'maplibre_logo'}:
    shutil.copyfile(src/f'res/drawable/{name}.webp',f'assets/{name}.webp')
Path('assets/starbucks_hi.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2)+'\n')
demo=(src/'java/com/mapconductor/example/DemoAppScreen.kt').read_text()
sections={}
for block in demo.split('SidebarSection(')[1:]:
    title=re.search(r'title = "([^"]+)"',block)[1]
    sections[title]=re.findall(r'SidebarItem\(id = "([^"]+)"',block)
assert sum(map(len,sections.values()))==43
Path('lib/sections.dart').write_text('const sections = '+json.dumps(sections,indent=2)+';\n')
