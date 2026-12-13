from pathlib import Path
import json,re,textwrap,shutil
src=Path('../../android-sdk/example-app/src/main')
code=next(src.rglob('MarkerBasicMapComponent.kt')).read_text()
rows=[]
for block in code.split('position = GeoPoint.fromLatLong(')[1:]:
    lat,lon=map(float,block.split(')')[0].split(','))
    extra=block.split('extra =')[1].strip()
    snippet=textwrap.dedent(extra.split('"""')[1]).strip() if extra.startswith('"""') else extra.split('"')[1]
    rows.append([lat,lon,snippet])
assert len(rows)==16
Path('assets/markers.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2))
for name in ['postoffice','human','ic_launcher_foreground','marker_with_label','wmo_00_clear']:
    shutil.copy(src/f'res/drawable/{name}.webp','assets')
shutil.copy(src/'assets/cluster_red.png','assets')
