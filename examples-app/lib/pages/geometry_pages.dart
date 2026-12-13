part of '../main.dart';

const geometryPages = {
  'circle',
  'rectangle',
  'polygon',
  'polygon-hole',
  'polygon-click',
  'polygon-geodesic',
  'polygons',
  'polyline',
  'polyline-click',
};
const hexPalette = [0x664285f4, 0x66ea4335, 0x66fbbc05, 0x6634a853];
const circlePalette = [
  0x0000ff,
  0xff0000,
  0x00ff00,
  0x00ffff,
  0xcccccc,
  0xff00ff,
];

class GeometryModel {
  double opacity = .3, width = 3;
  int palette = 0, rows = 3;
  final List<MarkerState> drops = [];
  final List<PolygonState> polygons = [];
  final List<RectangleState> rectangles = [];
  final List<PolylineState> lines = [];
  CircleState? circle;
  Offset? anchor;
  GeoPointInterface? click;
  List<GeoPoint> points(List values) => [
    for (final pair in values) GeoPoint.fromLatLong(pair[0], pair[1]),
  ];
  int get fill =>
      ((opacity * 255).round() << 24) |
      circlePalette[palette % circlePalette.length];
}

extension GeometryPages on DemoState {
  Future<void> projectClick() async {
    final point = geometry.click;
    if (point == null) return;
    final position = await c.holder.toScreenOffsetAsync(point);
    if (mounted && point == geometry.click) {
      geometry.anchor = position;
      refresh();
    }
  }

  Future<void> dropAt(
    GeoPointInterface point,
    String text, {
    bool append = false,
    int color = 0xffff0000,
  }) async {
    if (!append) geometry.drops.clear();
    final icon = DefaultMarkerIcon(fillColor: Color(color));
    if (!mounted) return;
    geometry.drops.add(
      MarkerState(
        position: point,
        id: 'clicked-${++variant}',
        icon: icon,
        animation: MarkerAnimation.Drop,
      ),
    );
    geometry.click = point;
    message(text);
    await projectClick();
    await c.compositionMarkers(geometry.drops);
  }

  Future<void> shapes() async {
    if (!geometryPages.contains(id)) return;
    final data =
        jsonDecode(await rootBundle.loadString('assets/geometry.json')) as Json;
    final g = geometry;
    final markers = <MarkerState>[];
    Future<void> handle(
      String key,
      GeoPointInterface p,
      int color,
      String label,
      void Function(GeoPointInterface) move, {
      bool draggable = true,
    }) async {
      final icon = DefaultMarkerIcon(
        fillColor: Color(color),
        label: label.isEmpty ? null : label,
        labelTextColor: id == 'rectangle' || id == 'polygon-hole'
            ? Colors.white
            : Colors.black,
        strokeColor: id == 'polygon' || id == 'polyline'
            ? Colors.black
            : Colors.white,
      );
      markers.add(
        MarkerState(
          id: key,
          position: p,
          icon: icon,
          draggable: draggable,
          onDrag: (m) => move(m.position),
          onDragEnd: (m) => move(m.position),
        ),
      );
    }

    switch (id) {
      case 'rectangle':
        const a = GeoPoint.fromLatLong(35.6745, 139.758),
            b = GeoPoint.fromLatLong(35.6855, 139.772);
        final box = RectangleState(
          id: 'area',
          bounds: sortedBounds(a, b),
          strokeWidth: 3,
          strokeColor: Color(0xffea580c),
          fillColor: Color(0x33ea580c),
          onClick: (e) => message(
            'area tapped at ${e.clicked.latitude.toStringAsFixed(4)}, ${e.clicked.longitude.toStringAsFixed(4)}',
          ),
        );
        g.rectangles.add(box);
        await handle('rect-sw', a, 0xff1d4ed8, 'SW', (p) {
          box.bounds = sortedBounds(p, box.bounds.northEast!);
          updatePolygons();
        });
        await handle('rect-ne', b, 0xffb91c1c, 'NE', (p) {
          box.bounds = sortedBounds(box.bounds.southWest!, p);
          updatePolygons();
        });
        for (int i = 0; i < 100; i++) {
          final r = i ~/ 10,
              col = i % 10,
              s = 35.6705 + r * .0009,
              w = 139.774 + col * .0009;
          g.rectangles.add(
            RectangleState(
              id: 'cell-$r-$col',
              bounds: sortedBounds(
                GeoPoint.fromLatLong(s, w),
                GeoPoint.fromLatLong(s + .00081, w + .00081),
              ),
              strokeColor: Color(0xff1e3a8a),
              strokeWidth: 1,
              fillColor: Color(0x332563eb),
              onClick: (event) {
                final cell = event.state;
                cell.fillColor = cell.fillColor == const Color(0xcc2563eb)
                    ? const Color(0x332563eb)
                    : const Color(0xcc2563eb);
                message(
                  'cell ${cell.id} ${cell.fillColor == const Color(0xcc2563eb) ? "on" : "off"}',
                );
                updatePolygons();
              },
            ),
          );
        }
        g.polygons.addAll(g.rectangles.map((e) => e.polygon));
        status = 'drag SW/NE, or tap a cell of the grid';
      case 'circle':
        final edge = Spherical.computeOffset(
          origin: hawaii,
          distance: 5000000,
          heading: 90,
        );
        final circle = g.circle = CircleState(
          id: 'circle',
          center: hawaii,
          radiusMeters: WGS84Geodesic.computeDistanceBetween(hawaii, edge),
          geodesic: true,
          strokeColor: Color(0x800000ff),
          strokeWidth: g.width,
          fillColor: Color(g.fill),
          onClick: (_) {
            g.palette++;
            updatePaint();
            message(
              'Circle clicked - Radius: ${g.circle!.radiusMeters.toInt()}m',
            );
          },
        );
        final line = PolylineState(
          id: 'circle-radius-line',
          points: [hawaii, edge],
          geodesic: true,
          strokeWidth: 3,
          strokeColor: Color(0xffffffff),
        );
        g.lines.add(line);
        await handle(
          'center_marker',
          hawaii,
          0xffff0000,
          '',
          (_) {},
          draggable: false,
        );
        await handle('edge_marker', edge, 0xff00ff00, '', (p) {
          circle.radiusMeters = WGS84Geodesic.computeDistanceBetween(hawaii, p);
          line.points = [hawaii, p];
          unawaited(c.compositionPolylines(g.lines));
          updatePaint();
        });
        await c.compositionCircles([circle]);
      case 'polyline' || 'polyline-click':
        final points = g.points(data[id]);
        final line = PolylineState(
          id: 'example_polyline',
          points: points,
          strokeWidth: 4,
          strokeColor: Color(0xffff0000),
          geodesic: true,
          onClick: id == 'polyline-click'
              ? (event) => dropAt(event.clicked, '', append: true)
              : null,
        );
        g.lines.add(line);
        if (id == 'polyline') {
          for (int i = 0; i < points.length; i++) {
            final last = i == points.length - 1;
            await handle(
              'waypoint_$i',
              points[i],
              i == 0 || last ? 0xff00ff00 : 0xffffff00,
              i == 0
                  ? 'S'
                  : last
                  ? 'E'
                  : '$i',
              (p) {
                line.points = [...line.points]..[i] = p;
                unawaited(c.compositionPolylines(g.lines));
              },
            );
          }
        }
      case 'polygon':
        final points = g.points(data[id]);
        final polygon = PolygonState(
          id: 'example_polygon',
          points: points,
          strokeWidth: g.width,
          strokeColor: Color(0xffff0000),
          fillColor: Color(g.fill),
        );
        g.polygons.add(polygon);
        for (int i = 0; i < points.length; i++) {
          await handle('vertex_$i', points[i], 0xffffff00, '', (p) {
            polygon.points = [...polygon.points]..[i] = p;
            updatePolygons();
          });
        }
      case 'polygon-hole':
        final holes = [for (final ring in data['holes']) g.points(ring)];
        final polygon = PolygonState(
          id: 'sapporo-hole',
          points: const [
            GeoPoint.fromLatLong(44.2, 140),
            GeoPoint.fromLatLong(44.2, 142.8),
            GeoPoint.fromLatLong(42, 142.8),
            GeoPoint.fromLatLong(42, 140),
          ],
          holes: holes,
          fillColor: Color(0xcc787880),
          strokeColor: Color(0xffff0000),
          strokeWidth: 2,
        );
        c.setCameraRestriction(
          CameraRestriction(
            bounds: sortedBounds(polygon.points[0], polygon.points[2]),
            minZoom: 9,
            maxZoom: 16,
          ),
        );
        g.polygons.add(polygon);
        for (int i = 0; i < holes.length; i++) {
          for (int j = 0; j < holes[i].length; j++) {
            await handle(
              'hole-$i-$j',
              holes[i][j],
              i == 0 ? 0xff2563eb : 0xfff97316,
              '${i + 1}',
              (p) {
                final copy = [
                  for (final h in polygon.holes) [...h],
                ];
                copy[i][j] = p;
                polygon.holes = copy;
                updatePolygons();
              },
            );
          }
        }
      case 'polygon-click':
        for (final (i, ring) in (data['california'] as List).indexed) {
          g.polygons.add(
            PolygonState(
              id: 'california-$i',
              points: g.points(ring),
              strokeColor: Color(0xb3ff0000),
              strokeWidth: 3,
              fillColor: Color(0x660000ff),
              onClick: (e) => dropAt(
                e.clicked,
                'Inside\n${e.clicked.latitude},${e.clicked.longitude}',
              ),
            ),
          );
        }
        c.setMapClickListener((point) => dropAt(point, 'Outside'));
      case 'polygon-geodesic':
        const points = [
          GeoPoint.fromLatLong(56.42, 23.66),
          GeoPoint.fromLatLong(2.95, 13.39),
          GeoPoint.fromLatLong(38.58, -87.82),
          GeoPoint.fromLatLong(56.42, 23.66),
        ];
        for (final geo in [false, true]) {
          g.polygons.add(
            PolygonState(
              id: 'triangle-$geo',
              points: points,
              geodesic: geo,
              zIndex: geo ? 1 : 0,
              strokeWidth: 3,
              fillColor: Color(geo ? 0x800000ff : 0x8000ff00),
              strokeColor: Color(geo ? 0x4dff0000 : 0x4dffff00),
              onClick: (e) => dropAt(
                e.clicked,
                geo ? 'Geodesic Triangle' : 'Linear Triangle',
                color: e.state.fillColor.toARGB32(),
              ),
            ),
          );
        }
      case 'polygons':
        buildHexagons();
    }
    if (g.lines.isNotEmpty) await c.compositionPolylines(g.lines);
    if (g.polygons.isNotEmpty) await c.compositionPolygons(g.polygons);
    if (markers.isNotEmpty) await c.compositionMarkers(markers);
  }

  void updatePolygons() {
    unawaited(c.compositionPolygons(geometry.polygons).catchError(fail));
    refresh();
  }

  void updatePaint() {
    final g = geometry;
    if (id == 'circle') {
      final circle = g.circle!;
      circle
        ..strokeWidth = g.width
        ..fillColor = Color(g.fill);
      unawaited(c.compositionCircles([circle]).catchError(fail));
      refresh();
    } else {
      g.polygons.first
        ..strokeWidth = g.width
        ..fillColor = Color(g.fill);
      updatePolygons();
    }
  }

  void buildHexagons() {
    final g = geometry;
    g.polygons.clear();
    for (int row = 0; row < g.rows; row++) {
      for (int col = 0; col < 10; col++) {
        final x = 139.6917 + col * .004 + (row.isOdd ? 0.002 : 0),
            y = 35.6895 - row * .004;
        g.polygons.add(
          PolygonState(
            id: 'hex-$row-$col',
            points: [
              for (int i = 0; i < 6; i++)
                GeoPoint.fromLatLong(
                  y + .0018 * math.sin(i * math.pi / 3),
                  x + .0018 * math.cos(i * math.pi / 3),
                ),
            ],
            strokeColor: Color(0xff444444),
            strokeWidth: 1,
            fillColor: Color(hexPalette[(g.palette + row + col) % 4]),
            onClick: (e) {
              e.state.fillColor = Color(0xcc9c27b0);
              updatePolygons();
            },
          ),
        );
      }
    }
  }

  Widget shapePanel() {
    final g = geometry;
    if (!ready) return error == null ? const SizedBox.shrink() : Text(error!);
    switch (id) {
      case 'polygon' || 'circle':
        return panel(id == 'polygon' ? 'Polygon Example' : 'Circle Example', [
          Text('Fill Opacity: ${g.opacity.toStringAsFixed(1)}'),
          Slider(
            key: const ValueKey('opacity'),
            value: g.opacity,
            onChanged: (v) {
              g.opacity = v;
              updatePaint();
            },
          ),
          Text('Stroke Width: ${g.width.toStringAsFixed(1)}dp'),
          Slider(
            max: 10,
            value: g.width,
            onChanged: (v) {
              g.width = v;
              updatePaint();
            },
          ),
        ]);
      case 'polygon-click':
        return panel('Polygon Example', [
          const Text('Tap inside & outside the polygon!'),
        ]);
      case 'polygon-hole':
        return panel('Hole Polygon', [
          const Text(
            'A regional polygon covering the Sapporo area with two triangular holes.\nDrag hole vertex markers to reshape the holes.',
          ),
        ]);
      case 'polyline-click':
        return panel('Polyline Example', [
          const Text(
            'Tap on the curved polyline. A marker would be placed on the tapped polyline.',
          ),
        ]);
      case 'rectangle':
        return panel('', [Text(status)]);
      case 'polygons':
        return panel('', [
          Wrap(
            children: [
              for (final label in ['−', '+', 'Recolor'])
                TextButton(
                  onPressed: () {
                    if (label == '+') {
                      g.rows++;
                    } else if (label == '−') {
                      if (g.rows == 0) return;
                      g.rows--;
                    } else {
                      g.palette++;
                    }
                    buildHexagons();
                    updatePolygons();
                  },
                  child: Text(label),
                ),
              Text('${g.polygons.length}'),
            ],
          ),
        ]);
      default:
        return const SizedBox.shrink();
    }
  }
}
