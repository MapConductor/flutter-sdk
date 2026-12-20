import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records what the binder hands the controller.
class _Recorder extends BaseMapViewController {
  final handed = <String, List<List<Object>>>{};
  final updated = <String, List<Object>>{};
  final onMap = <String, Set<String>>{};
  MarkerAnimationOverlayHost? animations;

  Future<void> _hand(String kind, List<ComponentState> data) async {
    handed.putIfAbsent(kind, () => []).add(List.of(data));
    onMap[kind] = {for (final s in data) s.id};
  }

  bool _has(String kind, ComponentState state) =>
      onMap[kind]?.contains(state.id) ?? false;

  Future<void> _update(String kind, ComponentState state) async =>
      updated.putIfAbsent(kind, () => []).add(state);

  List<Object> last(String kind) => handed[kind]!.last;

  @override
  Future<void> compositionMarkers(List<MarkerState> data) =>
      _hand('markers', data);
  @override
  Future<void> compositionCircles(List<CircleState> data) =>
      _hand('circles', data);
  @override
  Future<void> compositionPolylines(List<PolylineState> data) =>
      _hand('polylines', data);
  @override
  Future<void> compositionPolygons(List<PolygonState> data) =>
      _hand('polygons', data);
  @override
  Future<void> compositionGroundImages(List<GroundImageState> data) =>
      _hand('groundImages', data);
  @override
  Future<void> compositionRasterLayers(List<RasterLayerState> data) =>
      _hand('rasterLayers', data);
  @override
  bool hasMarker(MarkerState state) => _has('markers', state);
  @override
  bool hasCircle(CircleState state) => _has('circles', state);
  @override
  Future<void> updateMarker(MarkerState state) => _update('markers', state);
  @override
  Future<void> updateCircle(CircleState state) => _update('circles', state);
  @override
  void setMarkerAnimationOverlayHost(MarkerAnimationOverlayHost? host) =>
      animations = host;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Animations implements MarkerAnimationOverlayHost {
  @override
  void start(MarkerAnimationOverlayEntry entry) {}
  @override
  void cancel(String id) {}
}

class _Bubbles implements InfoBubbleHost {
  final shown = <List<String>>[];
  final moved = <String>[];
  var layouts = 0;
  var unbound = 0;
  @override
  void syncInfoBubbles(List<InfoBubbleEntry> entries) =>
      shown.add([for (final e in entries) e.id]);
  @override
  void updateInfoBubblePosition(String id) => moved.add(id);
  @override
  void updateAllLayouts() => layouts++;
  @override
  void unbind() => unbound++;
}

InfoBubbleEntry _bubble(String id, [Object content = '']) =>
    InfoBubbleEntry(id: id, positionProvider: () => _point, content: content);

MarkerAnimationOverlayEntry _animation(String id, void Function() onFinished) =>
    MarkerAnimationOverlayEntry(
      id: id,
      state: MarkerState(id: id, position: _point),
      icon: BitmapIcon(
        bitmap: Uint8List(0),
        anchor: Offset.zero,
        size: Size.zero,
      ),
      animation: MarkerAnimation.Drop,
      durationMillis: 300,
      onFinished: onFinished,
    );

class _Line extends MapContentContribution {
  const _Line(this.line);
  final PolylineState line;
  @override
  MapContentEffect createEffect(MapContentContext context) => _LineEffect();
}

class _LineEffect extends MapContentEffect {
  PolylineState? line;
  @override
  void update(_Line contribution) => line = contribution.line;
  @override
  void emit(MapViewScope scope) => scope.polyline(line!);
  @override
  void dispose() {}
}

// Binding renders what the collectors hold at once, as android's StateFlow
// hands its current value, except for a kind no content has declared yet
// (left to the app): the hand-over counts below start at the first content.

/// Lets the collectors' debounce (5 ms) and the renders run.
Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 30));

const _point = GeoPoint.fromLatLong(35, 139);

void main() {
  late MapViewScope scope;
  late MapViewBinder binder;
  late _Recorder controller;

  setUp(() {
    scope = MapViewScope();
    binder = MapViewBinder(scope);
    controller = _Recorder();
  });

  tearDown(() async {
    binder.unbindOverlays();
    await scope.dispose();
  });

  test('single and bulk declarations reach the controller together', () async {
    final a = MarkerState(id: 'a', position: _point);
    final b = MarkerState(id: 'b', position: _point);
    binder.bindOverlays(controller);
    await binder.applyContent(() => scope
      ..marker(a)
      ..markers([b]));
    await _settle();
    expect(controller.last('markers'), [same(a), same(b)]);

    await binder.applyContent(() {});
    await _settle();
    expect(controller.last('markers'), isEmpty);
  });

  test('contributions reach the map through the content host', () async {
    final line = PolylineState(
      id: 'leg',
      points: const [GeoPoint.fromLatLong(0, 0), GeoPoint.fromLatLong(1, 1)],
    );
    final host = MapContentHost(
      controller: controller,
      serviceRegistry: EmptyMapServiceRegistry,
      recompose: () async {},
    );
    binder.bindOverlays(controller);
    await binder.applyContent(() => scope.contribute(_Line(line)), host: host);
    await _settle();
    expect(controller.last('polylines'), [same(line)]);
    expect(host.identities, hasLength(1));

    await binder.applyContent(() {}, host: host);
    await _settle();
    expect(controller.last('polylines'), isEmpty);
    expect(host.identities, isEmpty);
  });

  test('a new object with a known id gives its values to the first one',
      () async {
    final first = CircleState(center: _point, radiusMeters: 10, id: 'c');
    binder.bindOverlays(controller);
    await binder.applyContent(() => scope.circles([first]));
    await _settle();

    await binder.applyContent(() => scope
        .circles([CircleState(center: _point, radiusMeters: 20, id: 'c')]));
    await _settle();
    expect(first.radiusMeters, 20);
    // Handed again (the copy is silent), with the first object.
    expect(controller.handed['circles'], hasLength(2));
    expect(controller.last('circles'), [same(first)]);
  });

  test('the same objects again are not handed again', () async {
    final list = [CircleState(center: _point, radiusMeters: 10, id: 'c')];
    binder.bindOverlays(controller);
    await binder.applyContent(() => scope.circles(list));
    await _settle();
    await binder.applyContent(() => scope.circles(list));
    await _settle();
    expect(controller.handed['circles'], hasLength(1));
  });

  test('a newer object declared again gives its values again', () async {
    final first = CircleState(center: _point, radiusMeters: 10, id: 'c');
    final newer = CircleState(center: _point, radiusMeters: 20, id: 'c');
    binder.bindOverlays(controller);
    await binder.applyContent(() => scope.circles([first]));
    await binder.applyContent(() => scope.circles([newer]));
    expect(first.radiusMeters, 20);
    // Written on the newer object, not on the map's: the next list brings it.
    newer.radiusMeters = 30;
    await binder.applyContent(() => scope.circles([newer]));
    expect(first.radiusMeters, 30);
    // The map's own objects again: nothing to copy, nothing handed.
    final handed = controller.handed['circles']!.length;
    await binder.applyContent(() => scope.circles([first]));
    await _settle();
    expect(controller.handed['circles'], hasLength(handed));
  });

  test('new objects with the same values are not handed again', () async {
    final first = CircleState(center: _point, radiusMeters: 10, id: 'c');
    binder.bindOverlays(controller);
    await binder.applyContent(() => scope.circles([first]));
    await _settle();
    await binder.applyContent(() => scope
        .circles([CircleState(center: _point, radiusMeters: 10, id: 'c')]));
    await _settle();
    expect(controller.handed['circles'], hasLength(1));
  });

  test('a state written in place reaches the controller as an update',
      () async {
    final marker = MarkerState(id: 'm', position: _point);
    binder.bindOverlays(controller);
    await binder.applyContent(() => scope.marker(marker));
    await _settle();

    marker.position = const GeoPoint.fromLatLong(36, 140);
    await _settle();
    expect(controller.updated['markers'], [same(marker)]);
    expect(controller.handed['markers'], hasLength(1));
  });

  test('content declared while unbound is rendered on bind', () async {
    final marker = MarkerState(id: 'm', position: _point);
    await binder.applyContent(() => scope.marker(marker));
    await _settle();
    expect(controller.handed, isEmpty);

    binder.bindOverlays(controller);
    await _settle();
    expect(controller.last('markers'), [same(marker)]);
  });

  test('unbinding stops renders, updates and the animation host', () async {
    final marker = MarkerState(id: 'm', position: _point);
    final animations = _Animations();
    binder.bindOverlays(controller, markerAnimations: animations);
    expect(controller.animations, same(animations));
    await binder.applyContent(() => scope.marker(marker));
    await _settle();

    binder.unbindOverlays();
    expect(controller.animations, isNull);
    marker.position = const GeoPoint.fromLatLong(36, 140);
    await binder.applyContent(() {});
    await _settle();
    expect(controller.updated['markers'], isNull);
    expect(controller.handed['markers'], hasLength(1));
  });

  test('without content nothing is rendered, so the app keeps the controller',
      () async {
    binder.bindOverlays(controller);
    await _settle();
    expect(controller.handed, isEmpty);
  });

  test('a kind the content never declared is left to the app', () async {
    final marker = MarkerState(id: 'm', position: _point);
    binder.bindOverlays(controller);
    await binder.applyContent(() => scope.circles(const []));
    await binder.applyContent(() => scope.marker(marker));
    await _settle();
    expect(controller.handed.keys, ['markers']);

    // Declared once, the content owns it: none of it takes it off.
    await binder.applyContent(() {});
    await _settle();
    expect(controller.last('markers'), isEmpty);
  });

  test('binding again does not render what was already rendered', () async {
    final marker = MarkerState(id: 'm', position: _point);
    binder.bindOverlays(controller);
    await binder.applyContent(() => scope.marker(marker));
    binder.unbindOverlays();
    final before = controller.handed['markers']!.length;
    binder.bindOverlays(controller);
    await _settle();
    expect(controller.handed['markers'], hasLength(before));
  });

  test('a render that throws goes to onError', () async {
    final errors = <Object>[];
    final failing = _Failing();
    final reporting = MapViewBinder(scope, onError: (e, _) => errors.add(e));
    reporting.bindOverlays(failing);
    await reporting.applyContent(
        () => scope.marker(MarkerState(id: 'm', position: _point)));
    await _settle();
    expect(errors, isNotEmpty);
    reporting.unbindOverlays();
  });

  test('the content\'s bubbles go to the host, kept across binds', () async {
    final bubbles = _Bubbles();
    await binder.applyContent(
      () => scope
        ..declareInfoBubble(_bubble('a', 1))
        ..declareInfoBubble(_bubble('b'))
        ..declareInfoBubble(_bubble('a', 2)),
    );
    // The later bubble with an id replaces the earlier one, in its place.
    expect([for (final e in scope.infoBubbles) e.id], ['b', 'a']);
    expect(scope.infoBubbles.last.content, 2);

    binder.bindOverlays(controller, infoBubbles: bubbles);
    expect(bubbles.shown, [
      ['b', 'a'],
    ]);
    await binder.applyContent(() => scope.declareInfoBubble(_bubble('b')));
    expect(bubbles.shown.last, ['b']);

    binder.unbindOverlays();
    expect(bubbles.unbound, 1);
    binder.bindOverlays(controller, infoBubbles: bubbles);
    expect(bubbles.shown.last, ['b']);
  });

  test('a marker moved in place moves its bubble', () async {
    final bubbles = _Bubbles();
    final marker = MarkerState(id: 'm', position: _point);
    binder.bindOverlays(controller, infoBubbles: bubbles);
    await binder.applyContent(
      () => scope
        ..marker(marker)
        ..declareInfoBubble(_bubble('m')),
    );
    await _settle();
    expect(bubbles.layouts, greaterThan(0));

    marker.position = const GeoPoint.fromLatLong(36, 140);
    await _settle();
    expect(bubbles.moved, ['m']);
  });

  test(
    'the scope\'s animations are the default host and finish on unbind',
    () async {
      binder.bindOverlays(controller);
      expect(controller.animations, same(scope.markerAnimations));
      var finished = 0;
      scope.markerAnimations.start(_animation('m', () => finished++));
      expect(scope.markerAnimations.entries, hasLength(1));

      binder.unbindOverlays();
      expect(finished, 1);
      expect(scope.markerAnimations.entries, isEmpty);
    },
  );

  group('add progress', () {
    late List<String> calls;
    void declare(List<String> ids) => scope.markers(
          [for (final id in ids) MarkerState(id: id, position: _point)],
          onAddStart: (total) => calls.add('start $total'),
          onAddProgress: (added, total) => calls.add('progress $added/$total'),
          onAddEnd: (total) => calls.add('end $total'),
        );
    // Past AddProgressTracker.settleMs.
    Future<void> quiet() =>
        Future<void>.delayed(const Duration(milliseconds: 600));

    setUp(() => calls = []);

    test('a collection reports its states reaching the map', () async {
      binder.bindOverlays(controller);
      await binder.applyContent(() => declare(['a', 'b']));
      await quiet();
      expect(calls, ['start 2', 'progress 2/2', 'end 2']);
    });

    test('a rebuild with the same values calls nothing', () async {
      binder.bindOverlays(controller);
      await binder.applyContent(() => declare(['a', 'b']));
      await quiet();
      calls.clear();
      // New objects, the same ids and values: the objects on the map stay.
      await binder.applyContent(() => declare(['a', 'b']));
      await quiet();
      expect(calls, isEmpty);
    });

    test('a list with new states counts only those', () async {
      binder.bindOverlays(controller);
      await binder.applyContent(() => declare(['a', 'b']));
      await quiet();
      calls.clear();
      await binder.applyContent(() => declare(['a', 'b', 'c']));
      await quiet();
      expect(calls, ['start 1', 'progress 1/1', 'end 1']);
    });

    test('a collection that leaves content stops being tracked', () async {
      binder.bindOverlays(controller);
      await binder.applyContent(() => declare(['a']));
      expect(scope.addProgress.size, 1);
      await binder.applyContent(() {});
      expect(scope.addProgress.size, 0);
      // Without callbacks a collection is not tracked at all.
      await binder.applyContent(() => scope.markers(
          [MarkerState(id: 'a', position: _point)]));
      expect(scope.addProgress.size, 0);
      await quiet();
      expect(calls, ['start 1']);
    });
  });
}

class _Failing extends _Recorder {
  @override
  Future<void> compositionMarkers(List<MarkerState> data) =>
      Future.error(StateError('no map'));
}
