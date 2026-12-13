part of '../main.dart';

class PinModel {
  final items = <MarkerState>[];
  final selected = <int>{};
  static const palette = [
    0xffffffff,
    0xff111827,
    0xffef4444,
    0xfff97316,
    0xffeab308,
    0xff22c55e,
    0xff3b82f6,
    0xffa855f7,
  ];
  final colors = [palette[0], palette[1], palette[1], palette[2]];
  final values = [2.0, 1.0];
}

extension PinPages on DemoState {
  void _addPin(
    GeoPoint position,
    Object extra, {
    String? key,
    MarkerIconInterface? icon,
  }) {
    final model = pinsModel;
    final items = model.items;
    final i = items.length;
    items.add(
      MarkerState(
        id: key ?? 'pin$i',
        position: position,
        extra: extra,
        icon: icon,

        onClick: (m) {
          if (extra is MarkerAnimation) {
            m.animate(extra);
            unawaited(c.updateMarker(m));
            return;
          }
          if (id == 'multiple-info-bubbles') {
            if (!model.selected.add(i)) model.selected.remove(i);
          } else {
            model.selected
              ..clear()
              ..add(i);
          }
          refresh();
        },
      ),
    );
  }

  Future<void> pins() async {
    final model = pinsModel;
    final items = model.items;
    const red = 0xffff0000, blue = 0xff0000ff, green = 0xff00ff00;
    DefaultMarkerIcon pin(int color, [String? label]) =>
        DefaultMarkerIcon(fillColor: Color(color), label: label);
    switch (id) {
      case 'marker-animation':
        animationMapComponent();
      case 'marker-basic':
        await markerBasicMapComponent();
      case 'marker-label-position':
        markerLabelPositionPage();
      case 'simple-info-bubble':
        _addPin(
          const GeoPoint.fromLatLong(37.7749, -122.4194),
          'San Francisco - The Golden Gate City',
          icon: pin(blue, 'SF'),
        );
      case 'rich-content-info-bubble':
        _addPin(
          const GeoPoint.fromLatLong(37.7694, -122.4862),
          'Golden Gate Park',
          icon: pin(green, '🌳'),
        );
      case 'multiple-info-bubbles':
        _addPin(
          const GeoPoint.fromLatLong(37.7749, -122.4194),
          'Restaurant A',
          icon: pin(red, '1'),
        );
        _addPin(
          const GeoPoint.fromLatLong(37.7849, -122.4094),
          'Hotel B',
          icon: pin(blue, '2'),
        );
        _addPin(
          const GeoPoint.fromLatLong(37.7649, -122.4294),
          'Shop C',
          icon: pin(green, '3'),
        );
      case 'styled-info-bubble':
        _addPin(
          const GeoPoint.fromLatLong(35.6812, 139.7671),
          'Custom Styled Bubble',
          icon: pin(model.colors[3]),
        );
    }
    if (id.contains('bubble'))
      model.selected.addAll(Iterable.generate(items.length));
    if (bubble && id != 'styled-info-bubble')
      c.setMapClickListener((_) {
        model.selected.clear();
        refresh();
      });
    await c.compositionMarkers(items);
  }

  Iterable<Widget> pinOverlays() sync* {
    final m = pinsModel;
    for (final (i, p) in anchors.indexed) {
      final marker = m.items[i];
      if (!m.selected.contains(i)) continue;
      final multiple = id == 'multiple-info-bubbles',
          styled = id == 'styled-info-bubble';
      final basic = id == 'marker-basic';
      final dark = basic && Theme.of(context).brightness == Brightness.dark;
      final content = id == 'marker-label-position'
          ? 'labelPosition: "${marker.extra}"'
          : marker.extra.toString();
      final rich = id == 'rich-content-info-bubble',
          simple = id == 'simple-info-bubble';
      yield CustomSingleChildLayout(
        delegate: _BubbleLayout(p, icon: marker.icon),
        child: InfoBubble(
          onTap: multiple
              ? () {
                  m.selected.remove(i);
                  refresh();
                }
              : null,
          bubbleColor: styled
              ? Color(m.colors[0])
              : dark
              ? Colors.black
              : Colors.white,
          borderColor: styled ? Color(m.colors[1]) : Colors.black,
          borderWidth: styled ? m.values[0] : 2,
          contentPadding: styled
              ? 10
              : rich
              ? 16
              : 8,
          cornerRadius: styled
              ? 6
              : rich
              ? 12
              : 4,
          child: Container(
            width: rich ? 200 : null,
            padding: simple ? const EdgeInsets.all(4) : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  content,
                  style: TextStyle(
                    color: simple
                        ? Theme.of(context).colorScheme.primary
                        : styled
                        ? Color(m.colors[2])
                        : dark
                        ? Colors.white
                        : Colors.black,
                    fontSize: basic || id == 'marker-label-position' ? 16 : 14,
                    fontFamily: id == 'marker-label-position'
                        ? 'monospace'
                        : null,
                  ),
                ),
                if (multiple)
                  const Text(
                    'Tap to close',
                    style: TextStyle(color: Colors.grey),
                  ),
                if (id == 'rich-content-info-bubble') ...[
                  const Text(
                    'A large urban park with gardens, museums, and recreational areas.',
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int j = 0; j < 5; j++)
                        Icon(
                          Icons.star,
                          color: j < 4 ? Colors.amber : Colors.grey,
                          size: 16,
                        ),
                      const Text('4.5/5'),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
  }

  Future<void> restylePin() async {
    final m = pinsModel;

    final icon = DefaultMarkerIcon(
      fillColor: Color(m.colors[3]),
      scale: m.values[1],
    );
    if (!mounted) return;
    m.items.single.icon = icon;
    await c.updateMarker(m.items.single);
  }

  Widget pinPanel() {
    if (id != 'styled-info-bubble' || !ready) return const SizedBox.shrink();
    final m = pinsModel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, name) in ['Fill', 'Stroke', 'Font', 'Marker'].indexed)
          Row(
            children: [
              SizedBox(width: 72, child: Text(name)),
              for (final color in PinModel.palette)
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      m.colors[i] = color;
                      refresh();
                      if (i == 3) unawaited(restylePin());
                    },
                    child: Container(
                      height: 25,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(color),
                        border: Border.all(
                          width: m.colors[i] == color ? 2 : 1,
                          color: m.colors[i] == color
                              ? Colors.blue
                              : Colors.grey,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        for (final (i, name) in ['Stroke Width', 'Marker Scale'].indexed)
          Row(
            children: [
              Text('$name: ${m.values[i].toStringAsFixed(2)}'),
              Expanded(
                child: Slider(
                  min: .5,
                  max: 2,
                  value: m.values[i],
                  onChanged: (v) {
                    m.values[i] = v;
                    refresh();
                    if (i == 1) unawaited(restylePin());
                  },
                ),
              ),
            ],
          ),
      ],
    );
  }
}
