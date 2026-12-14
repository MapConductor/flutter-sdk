part of 'main.dart';

extension Layers on DemoState {
  String get credit {
    final extra = switch (id) {
      'antenna-horizons' => 'OpenCellID · CC BY-SA 4.0',
      'boston-roads' ||
      'boston-buildings' => 'Overture Maps · TomTom · ODbL / Analyze Boston',
      'gbif-japan' => 'GBIF.org',
      'marker-postoffice' || 'heatmap-overlay' => '国土数値情報 郵便局データ',
      'geojson-layer' => '国土数値情報 鉄道データ',
      'marker-streettree' => '東京都 街路樹',
      'raster-layer' =>
        alternate
            ? '地理院タイル · GEBCO · 海上保安庁許可第292502号'
            : 'NASA Global Imagery Browse Services（GIBS / EOSDIS）',
      'pmtiles' => alternate ? 'USGS' : 'Protomaps',
      _ => google ? '' : 'MapLibre',
    };
    // Google draws its own attribution on the map.
    if (google) return extra;
    return '© OpenStreetMap contributors · $extra';
  }

  Future<void> antennaLayer(AntennaIndex index) async {
    final server = localServer ??= await LocalTileServer.startServer();
    if (!mounted) {
      await server.stop();
      return;
    }
    if (antennas != null) {
      await c.unmountRasterLayer('antenna');
      server.unregister('antenna');
    }
    final provider = antennas = AntennaTiles(index, carrierMask);
    server.register('antenna', provider);
    await c.mountRasterLayer(
      RasterLayerState(
        id: 'antenna',
        source: RasterLayerSource.UrlTemplate(
          template: server.urlTemplate(
            'antenna',
            256,
            cacheKey: 'c$carrierMask',
          ),
          tileSize: 256,
        ),
      ),
    );
    count = 0;
    for (int i = 0; i < 4; i++) {
      if (carrierMask & (1 << i) != 0) count += index.counts[i];
    }
    message('$count · 500 m');
  }

  Future<void> drawData({bool reload = false}) async {
    final bounds = (await c.visibleRegionAsync()).bounds;
    final sw = bounds.southWest!, ne = bounds.northEast!;
    final data = id == 'gbif-japan'
        ? await biodiversity.load([
            sw.longitude,
            sw.latitude,
            ne.longitude,
            ne.latitude,
          ], state.cameraPosition.zoom)
        : await dataset(
            id,
            bounds,
            variant: variant,
            area: id == 'boston-buildings' && variant == 0 ? bostonArea : null,
          );
    if (!mounted) return;
    final rows = data['features'] as List;
    count = rows.length;
    for (final (i, row) in rows.indexed) {
      row['id'] = 'row$i';
      if (id == 'boston-buildings') {
        final p = row['properties'];
        p['colour'] = variant == 2
            ? [
                '#facc15',
                '#f97316',
                '#ec4899',
                '#a855f7',
                '#ef4444',
                '#64748b',
                '#3b82f6',
                '#22c55e',
                '#94a3b8',
              ][p['use']]
            : switch (p['size']) {
                < 0 => '#94a3b8',
                < 15 => '#fef08a',
                < 30 => '#fdba74',
                < 60 => '#f97316',
                < 120 => '#dc2626',
                _ => '#7f1d1d',
              };
      }
    }
    if (google) {
      await drawDataOverlays(rows);
    } else if (reload) {
      await map.setGeoJsonSource('data', data);
    } else {
      await map.addGeoJsonSource('data', data);
      final types = rows.map((r) => r['geometry']['type']).toSet();
      if (id == 'heatmap-overlay') {
        await map.addHeatmapLayer(
          'data',
          'density',
          const ml.HeatmapLayerProperties(
            heatmapRadius: 24,
            heatmapOpacity: .8,
          ),
        );
        layerIds.add('density');
      } else {
        if (types.contains('Polygon') || id == 'gbif-japan') {
          await map.addFillLayer(
            'data',
            'lots',
            ml.FillLayerProperties(
              fillColor: id == 'boston-buildings'
                  ? ['get', 'colour']
                  : id == 'gbif-japan'
                  ? ['get', 'colour']
                  : id == 'kml-layer'
                  ? '#0088dd'
                  : '#06786f',
              fillOpacity: id == 'gbif-japan'
                  ? 190 / 255
                  : id == "kml-layer"
                  ? 127 / 255
                  : .65,
              fillOutlineColor: id == 'gbif-japan'
                  ? 'rgba(0,0,0,0.235)'
                  : id == 'kml-layer'
                  ? '#0066cc'
                  : '#003c38',
            ),
          );
          layerIds.add('lots');
        }
        if (types.contains('LineString')) {
          await map.addLineLayer(
            'data',
            'streets',
            ml.LineLayerProperties(
              lineColor: id == 'boston-roads'
                  ? [
                      'match',
                      ['get', 'size'],
                      0,
                      '#e8590c',
                      1,
                      '#f08c00',
                      2,
                      '#fab005',
                      3,
                      '#ffd43b',
                      4,
                      '#868e96',
                      5,
                      '#adb5bd',
                      '#74b816',
                    ]
                  : id == 'kml-layer'
                  ? '#ff0000'
                  : '#c13b12',
              lineWidth: id == 'boston-roads'
                  ? [
                      'match',
                      ['get', 'size'],
                      0,
                      5,
                      1,
                      4,
                      2,
                      3.5,
                      3,
                      3,
                      4,
                      2,
                      5,
                      1.5,
                      1,
                    ]
                  : id == 'kml-layer'
                  ? 4
                  : 3,
            ),
          );
          layerIds.add('streets');
        }
        if (types.contains('Point')) {
          if (id.startsWith('marker-postoffice')) {
            await officeSymbols();
          } else {
            final radius = id == 'marker-streettree' ? 5 : 4;
            await map.addCircleLayer(
              'data',
              'points',
              ml.CircleLayerProperties(
                circleColor: id == 'kml-layer' ? '#00cc00' : '#00806d',
                circleRadius: radius,
                circleStrokeColor: '#ffffff',
                circleStrokeWidth: 1,
                circleOpacity: .78,
              ),
            );
            layerIds.add('points');
            if (id == 'marker-streettree') {
              await map.addSymbolLayer(
                'data',
                'tree-labels',
                const ml.SymbolLayerProperties(
                  textField: ['get', 'name'],
                  textSize: 12,
                  textOffset: [0, 1.2],
                  textHaloColor: '#ffffff',
                  textHaloWidth: 1.5,
                ),
                minzoom: 16,
              );
              layerIds.add('tree-labels');
            }
          }
        }
      }
      map.onFeatureTapped.add((point, location, fid, layer, annotation) async {
        if (!mounted) return;
        try {
          final hits = await map.queryRenderedFeatures(point, layerIds, null);
          if (hits.isEmpty || !mounted) return;
          final props = hits.first['properties'] as Map;
          await featureTapped(props, geoPoint(location), fid);
        } catch (e, s) {
          fail(e, s);
        }
      });
    }
    if (id == 'gbif-japan') {
      message(biodiversity.label);
      return;
    }
    message(
      '$count features${id == "boston-buildings" ? " · ${["Downtown", "Buildings", "Parcels"][variant % 3]}" : ""}${google && id == 'heatmap-overlay' ? ' · heatmap: MapLibre only, points shown' : ''}',
    );
  }

  /// A tapped data feature: the MapLibre layers' `onFeatureTapped` and the
  /// Google overlays' `onClick` both land here.
  Future<void> featureTapped(Map props, GeoPoint location, Object? fid) async {
    if (id == 'gbif-japan') {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            '${props["records"]} records · ${props["species"]} species',
          ),
          content: FutureBuilder<String>(
            future: biodiversity.topSpecies(props['cell']),
            builder: (_, snapshot) => Text(
              snapshot.hasError
                  ? snapshot.error.toString()
                  : snapshot.data ?? 'Looking up species…',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      return;
    }
    if (inspectionPage) {
      details = props;
      if (id.startsWith('marker-')) {
        inspected = location;
        infoPosition = await c.screenOffset(inspected!);
      }
      refresh();
      return;
    }
    message(
      '${props["name"] ?? props["N02_003"] ?? fid} ${props["address"] ?? ""}',
    );
  }

  GeoPoint geoPoint(ml.LatLng value) =>
      GeoPoint.fromLatLong(value.latitude, value.longitude);
  Future<void> raster() async {
    String url = 'https://cyberjapandata.gsi.go.jp/xyz/std/{z}/{x}/{y}.png';
    if (id == 'raster-layer' && !alternate) url = 'https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/MODIS_Terra_CorrectedReflectance_TrueColor/default/2024-01-01/GoogleMapsCompatible_Level9/{z}/{y}/{x}.jpg';
    if (id == 'raster-header') {
      late final HeaderEcho listener;
      listener = probe = await HeaderEcho.start(transparentTilePng, (value) {
        if (mounted && listener == probe) message('X-Map-Test = $value');
      });
      url = listener.template;
    }
    await c.mountRasterLayer(
      RasterLayerState(
        id: 'tiles',
        opacity: id == 'raster-layer' ? rasterOpacity : 1,
        extraHeaders: id == 'raster-header'
            ? {'X-Map-Test': '${SelectedProviderStore.key}-$variant'}
            : null,
        source: RasterLayerSource.UrlTemplate(
          template: url,
          tileSize: 256,
          minZoom: id == 'raster-layer' ? 5 : 0,
          maxZoom: id == 'raster-layer' && !alternate ? 15 : 18,
        ),
      ),
    );
  }

  Future<void> pmtiles({bool move = true}) async {
    final server = archives ??= await ArchiveServer.start();
    if (!mounted) {
      await server.http.close();
      return;
    }
    final name = alternate ? 'whitney' : 'florence';
    server.fixture = widget.local;
    server.airplane = offline;
    server.generation = ++variant;
    if (!server.archives.containsKey(name)) await server.load(name);
    final archive = server.archives[name] ??= Archive(
      await rootBundle.load('assets/$name.pmtiles'),
    );
    final style = alternate
        ? <String, dynamic>{
            'version': 8,
            'sources': {
              'usgs': {'type': 'raster', 'tileSize': 512},
            },
            'layers': [
              {'id': 'imagery', 'source': 'usgs', 'type': 'raster'},
            ],
          }
        : jsonDecode(await rootBundle.loadString('assets/florence.json'))
              as Json;
    if (!alternate) style['glyphs'] = server.glyphTemplate;
    final source = style['sources'][alternate ? 'usgs' : 'protomaps'] as Map;
    source.remove('url');
    source['tiles'] = [server.template(name)];
    source['minzoom'] = archive.minZoom;
    source['maxzoom'] = archive.maxZoom;
    final json = jsonEncode(style);
    if (!mounted) return;
    if (!applyStyleJson('archive-$variant', json)) {
      // Google Maps has no style to put a vector archive in; the raster
      // archive goes on as a raster layer.
      await c.unmountRasterLayer('archive');
      if (alternate) {
        await c.mountRasterLayer(
          RasterLayerState(
            id: 'archive',
            source: RasterLayerSource.UrlTemplate(
              template: server.template(name),
              tileSize: 512,
              minZoom: archive.minZoom,
              maxZoom: archive.maxZoom,
            ),
          ),
        );
      }
    }
    if (move)
      state.moveCameraTo(
        alternate
            ? MapCameraPosition(
                position: const GeoPoint.fromLatLong(36.5785, -118.2923),
                zoom: 13,
              )
            : initial(id),
      );
    message(
      alternate
          ? 'USGS · Mt Whitney'
          : google
          ? 'Protomaps · Florence · $mapLibreStyleOnly'
          : 'Protomaps · Florence',
    );
  }
}

extension CloudPanel on DemoState {
  Widget cloudPanel() {
    final b = biodiversity;
    void update() {
      refresh();
      timer?.cancel();
      timer = Timer(
        const Duration(milliseconds: 250),
        () => unawaited(run(() => drawData(reload: true))),
      );
    }

    Widget options(
      List<String> values,
      int active,
      void Function(int) change,
    ) => Row(
      children: [
        for (final (i, label) in values.indexed)
          Expanded(
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: i == active
                    ? Theme.of(context).colorScheme.secondaryContainer
                    : null,
              ),
              onPressed: () {
                change(i);
                update();
              },
              child: Text(label),
            ),
          ),
      ],
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .51,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Biodiversity in Japan (GBIF)'),
            if (cloudEndpoint.isEmpty)
              const Text(cloudWarning, style: TextStyle(color: Colors.red)),
            options(
              taxa.values.toList(),
              taxa.keys.toList().indexOf(b.taxon),
              (i) => b.taxon = taxa.keys.elementAt(i),
            ),
            options(
              ['Records', 'Species'],
              b.species ? 1 : 0,
              (i) => b.species = i == 1,
            ),
            options(
              ['One year', 'One month, 2010–'],
              b.monthly ? 1 : 0,
              (i) => b.monthly = i == 1,
            ),
            Text(
              b.monthly
                  ? 'Month   ${MaterialLocalizations.of(context).formatMonthYear(DateTime(2010, b.month)).replaceAll("2010", "")}'
                  : 'Year   ${b.year}',
            ),
            Slider(
              min: b.monthly ? 1 : 1980,
              max: b.monthly ? 12 : 2025,
              divisions: b.monthly ? 11 : 45,
              value: (b.monthly ? b.month : b.year).toDouble(),
              onChanged: (v) {
                if (b.monthly) {
                  b.month = v.round();
                } else {
                  b.year = v.round();
                }
                update();
              },
            ),
            Text(busy ? 'Querying…' : b.label),
            const Text(
              'Occurrence data: GBIF.org. Counts follow where people look as much as where species live.',
              style: TextStyle(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

extension DataPanel on DemoState {
  bool get inspectionPage =>
      bulk && !id.startsWith('boston') && id != 'gbif-japan';
  Widget inspectionPanel() {
    if (id == 'heatmap-overlay' ||
        id == 'geojson-basic' ||
        id.startsWith('marker-'))
      return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 190),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: details.isEmpty
            ? Text(
                id == 'kml-layer'
                    ? 'Parsed from sample.kml. Tap a feature to inspect its properties.'
                    : 'Tap a feature to inspect its properties.',
              )
            : Table(
                columnWidths: const {0: FractionColumnWidth(.35)},
                children: [
                  const TableRow(children: [Text('Property'), Text('Value')]),
                  for (final entry in details.entries)
                    TableRow(
                      children: [
                        Text(entry.key.toString()),
                        Text(entry.value.toString()),
                      ],
                    ),
                ],
              ),
      ),
    );
  }

  Widget rasterPanel() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<bool>(
          initialValue: false,
          decoration: const InputDecoration(labelText: 'GSI layer'),
          items: const [
            DropdownMenuItem(value: false, child: Text('Relief map')),
            DropdownMenuItem(
              value: true,
              child: Text('Standard map (電子国土基本図)'),
            ),
          ],
          onChanged: (v) {
            if (v == null) return;
            unawaited(
              run(() async {
                alternate = v;
                await c.unmountRasterLayer('tiles');
                await raster();
              }),
            );
          },
        ),
        Text('Opacity: ${rasterOpacity.toStringAsFixed(1)}'),
        Slider(
          value: rasterOpacity,
          onChanged: (v) {
            rasterOpacity = v;
            refresh();
            rasterTimer?.cancel();
            rasterTimer = Timer(
              const Duration(milliseconds: 80),
              () => unawaited(
                run(() async {
                  await c.unmountRasterLayer('tiles');
                  await raster();
                }),
              ),
            );
          },
        ),
      ],
    ),
  );
}

extension OriginalControls on DemoState {
  Widget gesturesPanel() {
    final old = state.uiSettings;
    final v = [
      old.scrollGesture,
      old.zoomGesture,
      old.rotateGesture,
      old.tiltGesture,
    ];
    return Wrap(
      children: [
        for (final (i, label) in [
          'scrollGesture',
          'zoomGesture',
          'rotateGesture',
          'tiltGesture',
        ].indexed)
          SizedBox(
            width: 183,
            child: Row(
              children: [
                Expanded(child: Text(label)),
                Switch(
                  key: ValueKey(label),
                  value: v[i],
                  onChanged: (value) {
                    v[i] = value;
                    state.uiSettings = MapUISettings(
                      scrollGesture: v[0],
                      zoomGesture: v[1],
                      rotateGesture: v[2],
                      tiltGesture: v[3],
                    );
                    c.applyUISettings(state.uiSettings);
                    refresh();
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget bostonPanel() {
    Widget options(List<String> labels, int selected, bool area) =>
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, label) in labels.indexed)
                ChoiceChip(
                  label: Text(label),
                  selected: i == selected,
                  onSelected: ready && !busy
                      ? (_) => run(() async {
                          if (area) {
                            bostonArea = i;
                          } else {
                            variant = i;
                          }
                          await drawData(reload: true);
                        })
                      : null,
                ),
            ],
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (id == 'boston-buildings') ...[
          options(
            ['Downtown', 'City buildings', 'City parcels'],
            variant,
            false,
          ),
          if (variant == 0)
            options(
              ['0.8 × 1.1 km', '1.6 × 2.2 km', '3.2 × 4.4 km'],
              bostonArea,
              true,
            ),
        ] else
          FilterChip(
            label: const Text('Overlap check'),
            selected: alternate,
            onSelected: ready && !busy
                ? (value) => run(() async {
                    alternate = value;
                    final polygons = <PolygonState>[];
                    if (value)
                      for (int i = 0; i < 2500; i++) {
                        final y = 42.3500 + (i ~/ 50) * .0002,
                            x = -71.066 + (i % 50) * .0002;
                        polygons.add(
                          PolygonState(
                            id: 'overlap-$i',
                            points: [
                              GeoPoint.fromLatLong(y, x),
                              GeoPoint.fromLatLong(y, x + .00016),
                              GeoPoint.fromLatLong(y + .00016, x + .00016),
                              GeoPoint.fromLatLong(y + .00016, x),
                            ],
                            fillColor: Color(0xcc7c3aed),
                            strokeColor: Color(0xff4c1d95),
                            strokeWidth: 1,
                          ),
                        );
                      }
                    const center = GeoPoint.fromLatLong(42.355, -71.061);
                    await c.compositionPolygons(polygons);
                    await c.compositionCircles([
                      if (value)
                        CircleState(
                          id: 'overlap-circle',
                          center: center,
                          radiusMeters: 250,
                          fillColor: Color(0xcc0ea5e9),
                          strokeColor: Color(0xff0369a1),
                        ),
                    ]);
                    await c.compositionMarkers([
                      if (value)
                        MarkerState(id: 'overlap-marker', position: center),
                    ]);
                  })
                : null,
          ),
        Text(error ?? status),
      ],
    );
  }
}

extension PostOfficeLayers on DemoState {
  Future<void> officeSymbols() async {
    final data = await rootBundle.load('assets/postoffice.webp');
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      targetWidth: 72,
    );
    final image = (await codec.getNextFrame()).image;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await map.addImage('postoffice', png!.buffer.asUint8List(), false, 3);
    image.dispose();
    codec.dispose();
    await map.addSymbolLayer(
      'data',
      'offices',
      const ml.SymbolLayerProperties(
        iconImage: 'postoffice',
        iconAllowOverlap: true,
        iconAnchor: 'bottom',
      ),
    );
    layerIds.add('offices');
  }
}

/// The data pages on providers without MapLibre style layers (Google Maps):
/// the same GeoJSON drawn as MapConductor overlays, which tile themselves
/// when there are many — what android-sdk's sample pages do on every
/// provider. Taps come back through each overlay's `onClick`.
/// Shown where a page's content is a MapLibre style document.
const mapLibreStyleOnly = 'MapLibre style: not available on Google Maps';

extension ProviderStyle on DemoState {
  /// Applies a MapLibre style document; false on a provider without styles.
  bool applyStyleJson(String id, String json) {
    final target = state;
    if (target is! MapLibreViewState) return false;
    target.mapDesignType = MapLibreDesign(id: id, styleJsonURL: json);
    return true;
  }
}

extension DataOverlays on DemoState {
  static Color _hex(Object? value, Color fallback) {
    if (value is! String || !value.startsWith('#')) return fallback;
    final rgb = int.tryParse(value.substring(1), radix: 16);
    return rgb == null ? fallback : Color(0xff000000 | rgb);
  }

  static List<GeoPoint> _ring(List ring) => [
    for (final p in ring)
      GeoPoint.fromLatLong((p[1] as num).toDouble(), (p[0] as num).toDouble()),
  ];

  Future<void> drawDataOverlays(List rows) async {
    final polygons = <PolygonState>[];
    final lines = <PolylineState>[];
    final markers = <MarkerState>[];
    final pointIcon = id.startsWith('marker-postoffice')
        ? ImageIcon(asset: 'assets/postoffice.webp', scale: .5)
        : CircleIcon(
            fillColor: id == 'kml-layer'
                ? const Color(0xc700cc00)
                : const Color(0xc700806d),
            strokeColor: const Color(0xffffffff),
            iconSize: id == 'marker-streettree' ? 10 : 8,
          );
    for (final row in rows) {
      final fid = row['id'] as String;
      final props = (row['properties'] as Map?) ?? const {};
      final geometry = row['geometry'] as Map;
      final coordinates = geometry['coordinates'] as List;
      void clicked(GeoPoint at) =>
          unawaited(featureTapped(props, at, fid).catchError(fail));
      switch (geometry['type']) {
        case 'Polygon' || 'MultiPolygon':
          final shapes = geometry['type'] == 'Polygon'
              ? [coordinates]
              : coordinates;
          for (final (i, shape) in shapes.indexed) {
            final rings = [
              for (final ring in shape as List) _ring(ring as List),
            ];
            final fill = switch (id) {
              'boston-buildings' || 'gbif-japan' => _hex(
                props['colour'],
                const Color(0xff06786f),
              ).withValues(alpha: id == 'gbif-japan' ? 190 / 255 : .65),
              'kml-layer' => const Color(0x7f0088dd),
              _ => const Color(0xa606786f),
            };
            polygons.add(
              PolygonState(
                id: '$fid-$i',
                points: rings.first,
                holes: rings.skip(1).toList(),
                fillColor: fill,
                strokeColor: id == 'gbif-japan'
                    ? const Color(0x3c000000)
                    : id == 'kml-layer'
                    ? const Color(0xff0066cc)
                    : const Color(0xff003c38),
                strokeWidth: 1,
                onClick: (event) => clicked(GeoPoint.from(event.clicked)),
              ),
            );
          }
        case 'LineString' || 'MultiLineString':
          final parts = geometry['type'] == 'LineString'
              ? [coordinates]
              : coordinates;
          final size = props['size'];
          for (final (i, part) in parts.indexed) {
            lines.add(
              PolylineState(
                id: '$fid-$i',
                points: _ring(part as List),
                strokeColor: id == 'boston-roads'
                    ? switch (size) {
                        0 => const Color(0xffe8590c),
                        1 => const Color(0xfff08c00),
                        2 => const Color(0xfffab005),
                        3 => const Color(0xffffd43b),
                        4 => const Color(0xff868e96),
                        5 => const Color(0xffadb5bd),
                        _ => const Color(0xff74b816),
                      }
                    : id == 'kml-layer'
                    ? const Color(0xffff0000)
                    : const Color(0xffc13b12),
                strokeWidth: id == 'boston-roads'
                    ? switch (size) {
                        0 => 5,
                        1 => 4,
                        2 => 3.5,
                        3 => 3,
                        4 => 2,
                        5 => 1.5,
                        _ => 1,
                      }
                    : id == 'kml-layer'
                    ? 4
                    : 3,
                onClick: (event) => clicked(GeoPoint.from(event.clicked)),
              ),
            );
          }
        case 'Point':
          final position = GeoPoint.fromLatLong(
            (coordinates[1] as num).toDouble(),
            (coordinates[0] as num).toDouble(),
          );
          markers.add(
            MarkerState(
              id: fid,
              position: position,
              icon: pointIcon,
              onClick: (_) => clicked(position),
            ),
          );
      }
    }
    await c.compositionPolygons(polygons);
    await c.compositionPolylines(lines);
    await c.compositionMarkers(markers);
  }
}
