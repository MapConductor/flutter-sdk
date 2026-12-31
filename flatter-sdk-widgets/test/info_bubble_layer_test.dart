import 'package:flatter_sdk_widgets/flatter_sdk_widgets.dart';
import 'package:flutter/widgets.dart' hide Offset, Size;
import 'package:flutter_test/flutter_test.dart';

/// A projection that puts (lat, lng) at (lng * 10, lat * 10).
Future<Offset?> _project(GeoPointInterface p) async =>
    Offset(p.longitude * 10, p.latitude * 10);

Widget _layer(InfoBubbleLayerHost host) => Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [
        Positioned.fill(child: InfoBubbleLayer(host: host, project: _project)),
      ]),
    );

/// The content of a declared bubble, laid out at a known size.
Widget _box(String key) =>
    SizedBox(key: ValueKey('box-$key'), width: 40, height: 20);

/// The bubbles one run of `content` declares, as the binder hands them.
List<InfoBubbleEntry> _declare(void Function(MapViewScope) content) {
  final scope = MapViewScope();
  content(scope);
  return List.of(scope.declared.infoBubbles);
}

void main() {
  testWidgets('a marker bubble has its tail on the icon\'s infoAnchor',
      (tester) async {
    final host = InfoBubbleLayerHost();
    await tester.pumpWidget(_layer(host));
    host.syncInfoBubbles(_declare((scope) => scope.infoBubbleCustom(
          marker: MarkerState(
            id: 'm',
            position: const GeoPoint.fromLatLong(10, 20),
            // A 40 x 40 icon anchored at its bottom centre, the bubble on top.
            icon: _Icon(),
          ),
          tailOffset: const Offset(0.5, 1),
          child: _box('m'),
        )));
    await tester.pump();
    await tester.pump();
    // Point (200, 100); the icon's top centre is 40 above it.
    expect(tester.getRect(find.byKey(const ValueKey('box-m'))),
        const Rect.fromLTWH(180, 40, 40, 20));
  });

  testWidgets('a bubble follows its marker and leaves when not declared',
      (tester) async {
    final host = InfoBubbleLayerHost();
    final marker =
        MarkerState(id: 'm', position: const GeoPoint.fromLatLong(10, 20));
    await tester.pumpWidget(_layer(host));
    host.syncInfoBubbles(_declare((scope) => scope.infoBubble(
          position: const GeoPoint.fromLatLong(5, 5),
          child: const SizedBox(width: 10, height: 10),
        )));
    await tester.pump();
    await tester.pump();
    // InfoBubble: 8 of padding on each side and an 8 tail below.
    final bubble = tester.getRect(find.byType(InfoBubble));
    expect(bubble.bottomCenter, const Offset(50, 50));

    host.syncInfoBubbles(_declare((scope) =>
        scope.infoBubbleCustom(marker: marker, tailOffset: const Offset(0.5, 1),
            child: _box('m'))));
    await tester.pump();
    await tester.pump();
    expect(find.byType(InfoBubble), findsNothing);
    final before = tester.getRect(find.byKey(const ValueKey('box-m')));

    marker.position = const GeoPoint.fromLatLong(12, 20);
    host.updateInfoBubblePosition('m');
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(find.byKey(const ValueKey('box-m'))).top,
        before.top + 20);

    host.unbind();
    await tester.pump();
    expect(find.byKey(const ValueKey('box-m')), findsNothing);
  });

  testWidgets('bubbles stack as their markers, not in the declared order',
      (tester) async {
    // Paint order: the Stack draws its children first to last.
    List<String> stacked() => [
          for (final box in tester.widgetList<SizedBox>(find.byWidgetPredicate(
              (w) => w is SizedBox && w.key is ValueKey<String>)))
            (box.key! as ValueKey<String>).value,
        ];
    final south = MarkerState(
        id: 'south', position: const GeoPoint.fromLatLong(10, 20), icon: _Icon());
    final north = MarkerState(
        id: 'north', position: const GeoPoint.fromLatLong(12, 20), icon: _Icon());
    final host = InfoBubbleLayerHost();
    await tester.pumpWidget(_layer(host));
    void declare() => host.syncInfoBubbles(_declare((scope) => scope
      ..infoBubbleCustom(
          marker: south, tailOffset: const Offset(0.5, 1), child: _box('south'))
      ..infoBubbleCustom(
          marker: north, tailOffset: const Offset(0.5, 1), child: _box('north'))
      ..infoBubble(
          id: 'point',
          position: const GeoPoint.fromLatLong(11, 20),
          child: _box('point'))));
    declare();
    await tester.pump();
    await tester.pump();
    // Declared south, north, point; the one lower on screen is in front.
    expect(stacked(), ['box-north', 'box-point', 'box-south']);

    // The marker's zIndex first: read when the marker updates.
    north.zIndex = 1;
    host.updateInfoBubblePosition('north');
    await tester.pump();
    expect(stacked(), ['box-point', 'box-south', 'box-north']);

    // The map turned upside down: the northern one is lower on screen.
    north.zIndex = null;
    host.updateCamera(MapCameraPosition(
        position: const GeoPoint.fromLatLong(11, 20), bearing: 180));
    await tester.pump();
    expect(stacked(), ['box-south', 'box-point', 'box-north']);
  });

  testWidgets('attributions show as text at the bottom right', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: MapAttributionOverlay(attributions: [
        '<a href="https://www.openstreetmap.org/copyright">&copy; OSM</a>',
        'GSI',
      ]),
    ));
    expect(find.text('© OSM | GSI'), findsOneWidget);
  });

  test('attributions follow the camera, the design and the raster layers', () {
    final attributions = MapAttributions();
    final layer = RasterLayerState(
      id: 'r',
      source: RasterLayerSource.UrlTemplate(
        template: 'https://example.com/{z}/{x}/{y}.png',
        attributionRules: const [AttributionRule(attribution: 'Tiles')],
      ),
    );
    final camera = MapCameraPosition(
        position: const GeoPoint.fromLatLong(0, 0), zoom: 3);
    attributions.update(design: null, rasterLayers: [layer], camera: camera);
    expect(attributions.value, ['Tiles']);
    layer.visible = false;
    attributions.update(design: null, rasterLayers: [layer], camera: camera);
    expect(attributions.value, isEmpty);
  });
}

class _Icon implements MarkerIconInterface {
  @override
  double get scale => 1;
  @override
  Offset get anchor => const Offset(0.5, 1);
  @override
  double get iconSize => 40;
  @override
  Offset get infoAnchor => const Offset(0.5, 0);
  @override
  bool get debug => false;
  @override
  BitmapIcon toBitmapIcon() => throw UnimplementedError();
}
