part of '../main.dart';

extension OfflineMapPage on DemoState {
  Future<void> setupOffline() async {
    await package.load();
    final url = await package.serve();
    if (!mounted) {
      package.dispose();
      return;
    }
    offlineRoot = url;
    useArea(false);
  }

  void useArea(bool cached) async {
    final doc = jsonDecode(
      await rootBundle.loadString('assets/versatiles.json'),
    ) as Json;
    if (!mounted) return;
    final root = '$offlineRoot/${++variant}';
    package.airplane = offline = cached;
    for (final key in (doc['sources'] as Map).keys.toList()) {
      doc['sources'][key] = {
        'type': 'vector',
        'tiles': ['$root/tiles/{z}/{x}/{y}.mvt'],
        'maxzoom': 14,
        'attribution': '© OpenStreetMap contributors',
      };
    }
    doc['glyphs'] = '$root/glyphs/{fontstack}/{range}.pbf';
    doc['sprite'] = '$root/sprite';
    for (final layer in doc['layers']) {
      if (layer['layout']?['icon-image'] is String)
        layer['layout']['icon-image'] = layer['layout']['icon-image']
            .replaceFirst('base:', '');
    }
    state.mapDesignType = MapLibreDesign(
      id: 'offline-$variant',
      styleJsonURL: jsonEncode(doc),
    );
    styleAvailable = true;
    refresh();
  }

  Future<void> selectArea() async {
    final center = state.cameraPosition.position;
    final scale = id == 'pmtiles'
        ? math.pow(2, 13 - state.cameraPosition.zoom).toDouble()
        : 1.0;
    final pins = <MarkerState>[];
    for (final (key, sign, col) in [
      ('sw', -1, 0xff1d4ed8),
      ('ne', 1, 0xffb91c1c),
    ]) {
      pins.add(
        MarkerState(
          id: key,
          position: GeoPoint.fromLatLong(
            center.latitude + sign * .0155 * scale,
            center.longitude + sign * .0225 * scale,
          ),
          draggable: true,
          clickable: false,
          icon: DefaultMarkerIcon(
            label: key.toUpperCase(),
            labelTextColor: Colors.white,
            fillColor: Color(col),
          ),
          onDrag: (_) => unawaited(maskArea()),
          onDragEnd: (_) => unawaited(maskArea()),
        ),
      );
    }
    await c.compositionMarkers(pins);
    selecting = true;
    await maskArea();
  }

  Future<void> maskArea() async {
    final a = c.markers.getEntity('sw')!.state.position,
        b = c.markers.getEntity('ne')!.state.position;
    List<GeoPoint> ring(double pad) {
      final south = math.max(-85.0, math.min(a.latitude, b.latitude) - pad),
          north = math.min(85.0, math.max(a.latitude, b.latitude) + pad),
          west = math.max(-180.0, math.min(a.longitude, b.longitude) - pad),
          east = math.min(180.0, math.max(a.longitude, b.longitude) + pad);
      return [
        GeoPoint.fromLatLong(south, west),
        GeoPoint.fromLatLong(south, east),
        GeoPoint.fromLatLong(north, east),
        GeoPoint.fromLatLong(north, west),
      ];
    }

    await c.compositionPolygons([
      PolygonState(
        id: 'offline-mask',
        points: ring(6),
        holes: [ring(0)],
        fillColor: Color(0x80000000),
        strokeColor: Color(0),
        strokeWidth: 0,
        clickable: false,
        zIndex: 10000,
      ),
    ]);
  }

  Future<void> cancelSelection() async {
    selecting = false;
    await c.compositionMarkers([]);
    await c.compositionPolygons([]);
  }

  Future<void> download() async {
    await package.save(
      c.markers.getEntity('sw')!.state.position,
      c.markers.getEntity('ne')!.state.position,
      message,
    );
    if (!mounted) return;
    await cancelSelection();
    useArea(offline);
  }

  Widget offlinePanel() {
    final available = ready && !busy;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          children: [
            if (selecting) ...[
              FilledButton(
                onPressed: available ? () => run(download) : null,
                child: Text(busy ? 'Downloading…' : 'Download'),
              ),
              TextButton(
                onPressed: available ? () => run(cancelSelection) : null,
                child: const Text('Cancel'),
              ),
            ] else ...[
              FilledButton(
                onPressed: available ? () => run(selectArea) : null,
                child: const Text('Select area…'),
              ),
              FilterChip(
                selected: offline,
                label: Text(offline ? '✈ Airplane mode ON' : '✈ Airplane mode'),
                onSelected: available ? useArea : null,
              ),
              OutlinedButton(
                onPressed: available && package.length > 0
                    ? () => run(() async {
                        await package.clear();
                        useArea(offline);
                      })
                    : null,
                child: const Text('Clear'),
              ),
            ],
          ],
        ),
        Text(
          error ??
              (busy
                  ? status
                  : selecting
                  ? 'drag SW/NE to choose the area, then Download'
                  : package.length == 0
                  ? 'no package: Select area…, then Download'
                  : 'package: ${package.length} tiles, ${package.glyphs} glyph ranges, ${package.sprites} sprite files, z0-14, ${package.kb} KB'),
        ),
        Text(
          'mode=${offline ? "offline" : "online"} fetches: ${package.fetched} · hits: ${package.hits} · misses: ${package.misses}',
        ),
      ],
    );
  }
}
