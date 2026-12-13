part of '../main.dart';

class CampusModel {
  final corners = <MarkerState>[];
  final icons = <String, AbstractDefaultIcon>{};
  late final GroundImageState image;
  late final PolylineState frame;
  bool url = false;
  Timer? debounce;
}

extension GroundImagePage on DemoState {
  Future<void> campusPage() async {
    final m = campus;
    for (final (id, p, color) in [
      (
        'south_west',
        const GeoPoint.fromLatLong(-26.484901389754125, 31.2995982170105),
        0xff0000ff,
      ),
      (
        'north_east',
        const GeoPoint.fromLatLong(-26.473569450536356, 31.31288051605225),
        0xffff0000,
      ),
    ]) {
      for (final label in ['SW', 'NW', 'SE', 'NE']) {
        m.icons['$id$label'] = DefaultMarkerIcon(
          fillColor: Color(color),
          label: label,
          labelTextColor: Colors.white,
        );
      }
      m.corners.add(
        MarkerState(
          id: id,
          position: p,
          draggable: true,
          onDrag: (_) => unawaited(campusBounds()),
          onDragEnd: (_) => unawaited(campusBounds()),
        ),
      );
    }
    final bytes = await rootBundle.load('assets/university_of_eswatini.png');
    m.image = GroundImageState(
      id: 'campus',
      bounds: sortedBounds(m.corners.first.position, m.corners.last.position),
      image: bytes.buffer.asUint8List(),
      onClick: (_) {
        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Ground image clicked.')),
          );
      },
    );
    m.frame = PolylineState(
      id: 'groundimage-frame',
      points: [],
      strokeColor: Color(0xffffffff),
      strokeWidth: 3,
      clickable: false,
    );
    await campusBounds(initial: true);
  }

  Future<void> campusBounds({bool initial = false}) async {
    final m = campus;
    final a = m.corners.first.position, b = m.corners.last.position;
    final south = a.latitude <= b.latitude, west = a.longitude <= b.longitude;
    final first = '${south ? "S" : "N"}${west ? "W" : "E"}',
        last = '${south ? "N" : "S"}${west ? "E" : "W"}';
    m.corners.first.icon = m.icons['south_west$first'];
    m.corners.last.icon = m.icons['north_east$last'];
    m.image.bounds = sortedBounds(a, b);
    m.frame.points = [
      b,
      GeoPoint.fromLatLong(b.latitude, a.longitude),
      a,
      GeoPoint.fromLatLong(a.latitude, b.longitude),
      b,
    ];
    if (initial) {
      await c.compositionGroundImages([m.image]);
      await c.compositionPolylines([m.frame]);
      await c.compositionMarkers(m.corners);
    } else {
      await c.updateGroundImage(m.image);
      await c.updatePolyline(m.frame);
      for (final pin in m.corners) {
        await c.updateMarker(pin);
      }
    }
  }

  Widget campusPanel() {
    if (!ready) return const SizedBox.shrink();
    final m = campus;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Expanded(child: Text('image from URL')),
            Switch(
              value: m.url,
              onChanged: (v) => run(() async {
                final bytes = v
                    ? await _loadRemote(
                        'https://raw.githubusercontent.com/MapConductor/android-sdk/develop/example-app/src/main/res/drawable/university_of_eswatini.png',
                      )
                    : (await rootBundle.load(
                        'assets/university_of_eswatini.png',
                      )).buffer.asUint8List();
                if (bytes == null) throw StateError('Image unavailable');
                m.url = v;
                m.image.image = bytes;
                await c.updateGroundImage(m.image);
              }),
            ),
          ],
        ),
        if (error != null) Text(error!),
        Text('opacity: ${m.image.opacity.toStringAsFixed(2)}'),
        Slider(
          value: m.image.opacity,
          onChanged: (v) {
            m.image.opacity = v;
            refresh();
            m.debounce?.cancel();
            m.debounce = Timer(
              const Duration(milliseconds: 100),
              () => unawaited(c.updateGroundImage(m.image)),
            );
          },
        ),
      ],
    );
  }
}

Future<Uint8List?> _loadRemote(String url) {
  final done = Completer<Uint8List?>();
  RemoteImageLoader.load(url, done.complete);
  return done.future;
}
