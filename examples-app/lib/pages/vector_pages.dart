part of '../main.dart';

class VectorOptions {
  static const categories = ['Water', 'Land', 'Roads', 'Buildings', 'Labels'];
  static const presets = ['Roads', 'Night', 'Water', 'As authored'];
  final colors = [0xff3a7ca5, 0xfff2efe6, 0xffffffff, 0xffd9d0c9];
  final hidden = <int>{};
  double strength = .6, opacity = 1, lightness = 1;
  bool basemap = false, own = false;
  int preset = 0;
  Json? shortbread, bright;
  final roads = <String>{};
}

extension VectorPages on DemoState {
  bool get vectorPage => id == 'vector-style' || id == 'vector-tile';
  Future<Json> fetchStyle(String url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close().timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      return jsonDecode(await utf8.decoder.bind(res).join()) as Json;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> loadVector() async {
    final opts = vectorOptions;
    if (!widget.local) {
      try {
        opts.shortbread = await fetchStyle(
          'https://tiles.versatiles.org/assets/styles/colorful/style.json',
        );
      } catch (_) {
        /* Use the same bundled CC0 style when the style host is offline. */
      }
    }
    opts.shortbread ??= jsonDecode(
      await rootBundle.loadString('assets/versatiles.json'),
    ) as Json;
    if (!widget.local)
      opts.bright = await fetchStyle(MapLibreDesign.OsmBrightJa.styleJsonURL);
    installVector();
  }

  String grey() {
    final v = (vectorOptions.lightness * 255).round();
    return 'rgb($v,$v,$v)';
  }

  Object mixVector(Object value, int target, double strength) {
    if (value is List)
      return value
          .map(
            (v) =>
                v is String || v is List ? mixVector(v, target, strength) : v,
          )
          .toList();
    if (value is! String) return value;
    final matches = RegExp(r'^rgb\((\d+),\s*(\d+),\s*(\d+)\)$')
        .firstMatch(value);
    final hex = RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value);
    if (matches == null && !hex) return value;
    int channel(int i) {
      final start = hex
          ? int.parse(value.substring(1 + i * 2, 3 + i * 2), radix: 16)
          : int.parse(matches!.group(i + 1)!);
      final end = (target >> (16 - i * 8)) & 255;
      return (start + (end - start) * strength).round();
    }

    return 'rgb(${channel(0)},${channel(1)},${channel(2)})';
  }

  void installVector() {
    final opts = vectorOptions;
    final tile = id == 'vector-tile';
    final own = !tile && opts.own && opts.bright != null;
    final doc =
        jsonDecode(jsonEncode(own ? opts.bright : opts.shortbread)) as Json;
    if (!own) {
      for (final name in (doc['sources'] as Map).keys.toList()) {
        final old = doc['sources'][name];
        doc['sources'][name] = {
          'type': 'vector',
          'tiles': [
            'https://vector.openstreetmap.org/shortbread_v1/{z}/{x}/{y}.mvt',
          ],
          'minzoom': 0,
          'maxzoom': 14,
          'attribution': old['attribution'] ?? '© OpenStreetMap contributors',
        };
      }
      if (doc['sprite'] is List) doc['sprite'] = doc['sprite'][0]['url'];
    }
    opts.roads.clear();
    for (final l in doc['layers']) {
      final String key = l['id'],
          type = l['type'],
          src = l['source-layer'] ?? '';
      final paint = l['paint'] ??= <String, dynamic>{};
      final label = type == 'symbol', bg = type == 'background';
      final water = src.startsWith('water') || src == 'ocean';
      final road = [
        'streets',
        'street_polygons',
        'transportation',
      ].contains(src);
      final casing = key.endsWith(':outline') || key.contains('casing');
      final category = label
          ? 4
          : water
          ? 0
          : road
          ? 2
          : src.startsWith('building')
          ? 3
          : bg || ['land', 'landcover', 'landuse', 'sites'].contains(src)
          ? 1
          : -1;
      final color = label ? 'text-color' : '$type-color';
      final old = paint[color] ?? '#000000';
      if (label && l['layout']?['icon-image'] is String)
        l['layout']['icon-image'] = l['layout']['icon-image'].replaceFirst(
          'base:',
          '',
        );
      if (tile) {
        if (opts.hidden.contains(category))
          (l['layout'] ??= {})['visibility'] = 'none';
        if (category >= 0 && category < 4)
          paint[color] = mixVector(old, opts.colors[category], opts.strength);
        if (opts.opacity < 1) {
          final prop = label ? 'text-opacity' : '$type-opacity';
          final current = paint[prop] ?? 1;
          if (current is num) paint[prop] = current * opts.opacity;
          if (label) paint['icon-opacity'] = opts.opacity;
        }
      } else {
        if (road && !casing && type == 'line') opts.roads.add(key);
        switch (opts.preset) {
          case 0:
            if (label) (l['layout'] ??= {})['visibility'] = 'none';
            paint[color] = road ? (casing ? '#303030' : grey()) : '#000000';
            final width = paint['line-width'];
            if (road && !casing && width is num)
              paint['line-width'] = width * 1.4;
            if (road &&
                !casing &&
                width is List &&
                width.first == 'interpolate') {
              for (int j = 4; j < width.length; j += 2) {
                if (width[j] is num) width[j] = width[j] * 1.4;
              }
            }
          case 1:
            paint[color] = road && !casing
                ? grey()
                : water
                ? '#0b1b2b'
                : mixVector(old, 0xff000000, .55);
          case 2:
            if (!bg && (!water || type != 'fill'))
              (l['layout'] ??= {})['visibility'] = 'none';
            if (bg || water) paint[color] = bg ? '#f2f2f2' : '#2e6fb7';
        }
      }
    }
    if (tile && !opts.basemap && opts.bright != null) {
      final base = opts.bright!;
      doc['sources'].addAll(base['sources']);
      doc['layers'] = [
        for (final l in base['layers']) {...l, 'id': 'base-${l["id"]}'},
        ...doc['layers'],
      ];
    }
    state.mapDesignType = MapLibreDesign(
      id: 'shortbread-${++variant}',
      styleJsonURL: jsonEncode(doc),
    );
    if (mounted) refresh();
  }

  Future<void> lightness(double value) async {
    vectorOptions.lightness = value;
    refresh();
    if (vectorOptions.preset >= 2) return;
    for (final key in vectorOptions.roads.toList()) {
      if (!mounted || value != vectorOptions.lightness) return;
      await map.setLayerProperties(
        key,
        ml.LineLayerProperties(lineColor: grey()),
      );
    }
  }

  Widget vectorPanel() {
    final o = vectorOptions;
    Widget chips(List<Widget> children) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: children),
    );
    Widget slider(
      String title,
      double value,
      ValueChanged<double> change, {
      bool apply = false,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$title ${value.toStringAsFixed(2)}'),
        Slider(
          value: value,
          onChanged: change,
          onChangeEnd: apply ? (_) => installVector() : null,
        ),
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (id == 'vector-style') ...[
          chips([
            for (final (i, label) in VectorOptions.presets.indexed)
              ChoiceChip(
                label: Text(label),
                selected: o.preset == i,
                onSelected: (_) {
                  o.preset = i;
                  installVector();
                },
              ),
          ]),
          FilterChip(
            label: const Text("Adjust the map's own style"),
            selected: o.own,
            onSelected: (v) {
              o.own = v;
              installVector();
            },
          ),
          slider(
            'Road lightness',
            o.lightness,
            (v) => unawaited(lightness(v).catchError(fail)),
          ),
        ] else ...[
          chips([
            FilterChip(
              label: const Text('As basemap'),
              selected: o.basemap,
              onSelected: (v) {
                o.basemap = v;
                installVector();
              },
            ),
            for (final text in ['Auto', '256px', '512px'])
              ChoiceChip(
                label: Text(text),
                selected: text == 'Auto',
                onSelected: null,
              ),
          ]),
          chips([
            for (final (i, label) in VectorOptions.categories.indexed)
              FilterChip(
                label: Text(label),
                selected: !o.hidden.contains(i),
                onSelected: (v) {
                  if (v) {
                    o.hidden.remove(i);
                  } else {
                    o.hidden.add(i);
                  }
                  installVector();
                },
              ),
          ]),
          Row(
            children: [
              for (int i = 0; i < 4; i++)
                IconButton(
                  icon: Icon(Icons.square, color: Color(o.colors[i])),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(VectorOptions.categories[i]),
                      content: Wrap(
                        children: [
                          for (final color in [
                            0xffffffff,
                            0xffd9d0c9,
                            0xff9e9e9e,
                            0xff424242,
                            0xff000000,
                            0xff3a7ca5,
                            0xff2e7d32,
                            0xfff2efe6,
                            0xffe65100,
                            0xff8e24aa,
                          ])
                            IconButton(
                              icon: Icon(Icons.square, color: Color(color)),
                              onPressed: () {
                                o.colors[i] = color;
                                Navigator.pop(ctx);
                                installVector();
                              },
                            ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          slider('Tint strength', o.strength, (v) {
            o.strength = v;
            refresh();
          }, apply: true),
          slider('Opacity', o.opacity, (v) {
            o.opacity = v;
            refresh();
          }, apply: true),
        ],
      ],
    );
  }
}
