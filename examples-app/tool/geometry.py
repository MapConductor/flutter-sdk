"""Extract vertex sequences from the Android source, including its precision."""
from pathlib import Path
import re,json
src=Path('../../android-sdk/example-app/src/main')
def source(name):
    return next(src.rglob(name+'.kt')).read_text()
def points(text):
    return [[float(y),float(x)] for y,x in re.findall(r'GeoPoint(?:.fromLatLong)?\((-?[\d.]+), (-?[\d.]+)\)',text)]
data={'polygon':points(source('PolygonMapPageViewModel'))[:12],
      'polyline':points(source('PolylinePageViewModel').split('private var polylinePoints')[1])[:6],
      'polyline-click':points(source('PolylineClickPageViewModel').split('private val polylinePoints')[1])[:3],
      'california':[points(r) for r in source('California').split('listOf(')[2:]],
      'holes':[points(r) for r in source('HolePolygonMapPageViewModel').split('private var holes')[1].split('override val polygonState')[0].split('listOf(')[2:]]}
print({k:len(v) for k,v in data.items()})
Path('assets/geometry.json').write_text(json.dumps(data))
for name in ('tokyo','newyork','honolulu','london','sydney'):
    path=Path('assets')/(name+'.webp')
    path.write_bytes((src/'res/drawable'/path.name).read_bytes())
