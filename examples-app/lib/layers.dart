part of 'main.dart';

extension Layers on DemoState {
  String get credit {
    final extra = switch (id) {
      'antenna-horizons' => 'OpenCellID · CC BY-SA 4.0',
      'boston-roads' ||
      'boston-buildings' => 'Overture Maps · TomTom · ODbL / Analyze Boston',
      'gbif-japan' => 'GBIF.org',
      'marker-postoffice' ||
      'marker-postoffice-cluster' ||
      'heatmap-overlay' => '国土数値情報 郵便局データ',
      'geojson-layer' => '国土数値情報 鉄道データ',
      'marker-streettree' => '東京都 街路樹',
      'raster-layer' =>
        alternate
            ? '地理院タイル · GEBCO · 海上保安庁許可第292502号'
            : 'NASA Global Imagery Browse Services（GIBS / EOSDIS）',
      'pmtiles' => alternate ? 'USGS' : 'Protomaps',
      _ => 'MapLibre',
    };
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
    final bounds = (await c.holder.visibleRegion()).bounds;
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
    if (reload) {
      await map.setGeoJsonSource('data', data);
    } else {
      final cluster = id == 'marker-postoffice-cluster';
      if (cluster) {
        await map.addSource(
          'data',
          ml.GeojsonSourceProperties(
            data: data,
            cluster: true,
            clusterRadius: 80,
            clusterMinPoints: 3,
            clusterMaxZoom: 14,
          ),
        );
      } else {
        await map.addGeoJsonSource('data', data);
      }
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
            await officeSymbols(cluster);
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
          if (inspectionPage && !props.containsKey('point_count')) {
            details = props;
            if (id.startsWith('marker-')) {
              inspected = geoPoint(location);
              infoPosition = await c.holder.toScreenOffsetAsync(inspected!);
            }
            refresh();
            return;
          }
          if (props.containsKey('point_count')) {
            state.moveCameraTo(
              MapCameraPosition(
                position: geoPoint(location),
                zoom: state.cameraPosition.zoom + 2,
              ),
            );
          }
          message(
            '${props["name"] ?? props["N02_003"] ?? props["point_count"] ?? fid} ${props["address"] ?? ""}',
          );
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
      '$count features${id == "boston-buildings" ? " · ${["Downtown", "Buildings", "Parcels"][variant % 3]}" : ""}',
    );
  }

  GeoPoint geoPoint(ml.LatLng value) =>
      GeoPoint.fromLatLong(value.latitude, value.longitude);
  Future<void> raster() async {
    String url = 'https://cyberjapandata.gsi.go.jp/xyz/std/{z}/{x}/{y}.png';
    if (id == 'raster-layer' && !alternate) url = 'https://gibs.earthdata.nasa.gov/wmts/epsg3857/best/MODIS_Terra_CorrectedReflectance_TrueColor/default/2024-01-01/GoogleMapsCompatible_Level9/{z}/{y}/{x}.jpg';
    if (id == 'raster-header') {
      final listener = probe = await HttpServer.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      url = 'http://127.0.0.1:${listener.port}/{z}/{x}/{y}.png';
      listener.listen((r) async {
        final value = r.headers.value('X-Map-Test');
        if (mounted && listener == probe) message('X-Map-Test = $value');
        r.response.headers.contentType = ContentType('image', 'png');
        r.response.add(transparentTilePng);
        await r.response.close();
      });
    }
    await c.mountRasterLayer(
      RasterLayerState(
        id: 'tiles',
        opacity: id == 'raster-layer' ? rasterOpacity : 1,
        extraHeaders: id == 'raster-header'
            ? {'X-Map-Test': 'maplibre-$variant'}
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
      await server.http.close(force: true);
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
    state.mapDesignType = MapLibreDesign(
      id: 'archive-$variant',
      styleJsonURL: json,
    );
    if (move)
      state.moveCameraTo(
        alternate
            ? MapCameraPosition(
                position: const GeoPoint.fromLatLong(36.5785, -118.2923),
                zoom: 13,
              )
            : initial(id),
      );
    message(alternate ? 'USGS · Mt Whitney' : 'Protomaps · Florence');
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
    if (id == 'marker-postoffice-cluster')
      return Row(
        children: [
          const Text('Controls'),
          Switch(
            value: alternate,
            onChanged: ready
                ? (v) {
                    alternate = v;
                    refresh();
                    unawaited(debugClusters().catchError(fail));
                  }
                : null,
          ),
          const Text('debug'),
        ],
      );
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
  Future<void> officeSymbols(bool cluster) async {
    for (final name in ['postoffice', if (cluster) 'cluster_red']) {
      final data = await rootBundle.load(
        name == 'postoffice'
            ? 'assets/postoffice.webp'
            : 'assets/cluster_red.png',
      );
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        targetWidth: name == 'postoffice' ? 72 : 144,
      );
      final image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await map.addImage(name, png!.buffer.asUint8List(), false, 3);
      image.dispose();
      codec.dispose();
    }
    await map.addSymbolLayer(
      'data',
      'offices',
      const ml.SymbolLayerProperties(
        iconImage: 'postoffice',
        iconAllowOverlap: true,
        iconAnchor: 'bottom',
      ),
      filter: cluster
          ? [
              '!',
              ['has', 'point_count'],
            ]
          : null,
    );
    layerIds.add('offices');
    if (cluster) {
      const count = ['get', 'point_count'];
      await map.addSymbolLayer(
        'data',
        'groups',
        const ml.SymbolLayerProperties(
          iconImage: 'cluster_red',
          iconAllowOverlap: true,
          textAllowOverlap: true,
          textColor: '#ffffff',
          textSize: 13,
          textField: [
            'case',
            ['>', count, 1000],
            '1k+',
            ['>', count, 200],
            '200+',
            ['>', count, 100],
            '100+',
            ['to-string', count],
          ],
        ),
        filter: ['has', 'point_count'],
      );
      layerIds.add('groups');
    }
  }

  Future<void> debugClusters() async {
    final epoch = ++clusterRevision;
    if (!alternate) {
      await c.compositionPolygons([]);
      return;
    }
    final size = c.holder.size!;
    final features = await map.queryRenderedFeaturesInRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      ['groups'],
      null,
    );
    final polys = <PolygonState>[];
    final seen = <int>{};
    for (final feature in features) {
      if (!mounted || epoch != clusterRevision) return;
      final p = feature['properties'];
      final key = (p['cluster_id'] as num).toInt();
      if (!seen.add(key)) continue;
      final leaves = await map.getClusterLeaves(
        'data',
        key,
        limit: (p['point_count'] as num).toInt(),
      );
      final points = [
        for (final leaf in leaves)
          GeoPoint.fromLatLong(
            (leaf['geometry']['coordinates'][1] as num).toDouble(),
            (leaf['geometry']['coordinates'][0] as num).toDouble(),
          ),
      ];
      final hull = officeHull(points);
      if (hull.length >= 3)
        polys.add(
          PolygonState(
            id: 'cluster-$key',
            points: hull,
            fillColor: Color(0x22ff0000),
            strokeColor: Color(0xffff0000),
            strokeWidth: 1,
            clickable: false,
          ),
        );
    }
    if (mounted && epoch == clusterRevision) await c.compositionPolygons(polys);
  }
}

List<GeoPoint> officeHull(List<GeoPoint> points) {
  points.sort(
    (a, b) => a.longitude == b.longitude
        ? a.latitude.compareTo(b.latitude)
        : a.longitude.compareTo(b.longitude),
  );
  List<GeoPoint> half(Iterable<GeoPoint> seq) {
    final chain = <GeoPoint>[];
    for (final p in seq) {
      while (chain.length >= 2) {
        final a = chain[chain.length - 2], b = chain.last;
        if ((b.longitude - a.longitude) * (p.latitude - a.latitude) >
            (b.latitude - a.latitude) * (p.longitude - a.longitude))
          break;
        chain.removeLast();
      }
      chain.add(p);
    }
    if (chain.isNotEmpty) chain.removeLast();
    return chain;
  }

  return [...half(points), ...half(points.reversed)];
}
