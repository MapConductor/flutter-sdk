"""Refresh catalog and data from the sibling Android app. Run from the Flutter app root."""
import json, re, zipfile, shutil
from pathlib import Path
src = Path('../../android-sdk/example-app/src/main')
assets = src/'assets'
for file in ['tokyo-trees.bin','sample.kml','boston','antennas']:
    p = assets/file
    if p.is_dir():
        shutil.copytree(p,'assets/'+file,dirs_exist_ok=True)
    else:
        shutil.copy(p,'assets')
shutil.copy(src/'res/drawable/university_of_eswatini.png','assets')
def kotlin(name):
    return next(src.rglob(name+'.kt')).read_text()
menu = dict(re.findall(r'SidebarItem\(id = "([^"]+)", title = "([^"]+)"',kotlin('DemoAppScreen')))
menu['raster-header']='Raster Header Probe'
Path('lib/catalog.dart').write_text('const catalog = '+json.dumps(menu,indent=2)+';\n')
features=[]
for path in sorted(assets.glob('P30*.zip')):
    with zipfile.ZipFile(path) as z:
        features.extend(json.loads(z.read(next(n for n in z.namelist() if n.endswith('.geojson'))))['features'])
Path('assets/post.geojson').write_text(json.dumps(dict(type='FeatureCollection',features=features),ensure_ascii=False,separators=(',',':')))
s=kotlin('PMTilesSamples')
style=s.split('val vectorStyle')[1].split('"""')[1].replace('$VECTOR_URL',s.split('VECTOR_URL = "')[1].split('"')[0]).replace('$KIND',s.split('KIND = """')[1].split('"""')[0])
style=re.sub(r'\$\{OSM_ATTRIBUTION.*?\}', '© OpenStreetMap contributors',style)
Path('assets/florence.json').write_text(json.dumps(json.loads(style)))
print(len(menu),len(features))
basic=kotlin('BasicGeoJSONMapPage').split('"""')[1]
Path('assets/dubai.geojson').write_text(json.dumps(json.loads(basic)))
with zipfile.ZipFile(assets/'N02-22_GML.zip') as z:
    for name in z.namelist():
        if name.endswith('.geojson'):
            Path('assets/rail.geojson').write_bytes(z.read(name))
        elif name.endswith('README.md'):
            Path('assets/rail.md').write_bytes(z.read(name))
