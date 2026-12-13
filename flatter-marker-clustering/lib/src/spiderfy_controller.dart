import 'dart:async';
import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'cluster_geometry.dart';
import 'cluster_marker_renderer.dart' show bitmapIconOf;
import 'marker_cluster.dart';
import 'spiderfy_layout.dart';

/// クラスタをクリックしたときに、メンバーを扇状に開く機能（spiderfy）。
///
/// 同じ場所に複数のマーカーがあると、いくらズームしても分離できない。
/// そこで minZoom 以上でクラスタをクリックしたら、メンバーの複製を
/// 画面上で開いて脚のポリラインでつなぐ。もう一度クリックするか、
/// 再クラスタ（カメラ移動・データ変更）が起きると閉じる。
///
/// **複製で描く**のが要点。`spider_` 接頭辞の別マーカーを出し入れするだけ
/// なら、閉じる処理は「消す」だけで済む。
///
/// android-sdk の `SpiderfyController.kt` と同じ状態遷移。画面上の距離
/// （markerSizePx など）は holder の画面座標と同じ単位で、Flutter では論理 px。
class SpiderfyController<ActualMarker> {
  SpiderfyController({
    required ClusterGeometry geometry,
    required SpiderfyLayout layout,
    required MarkerManager<ActualMarker> markerManager,
    required Map<String, MarkerEntityInterface<ActualMarker>>
    renderedMarkerEntities,
    required MarkerIconInterface defaultMarkerIcon,
    required double? minZoom,
    required double markerSizePx,
    required double markerMarginPx,
    required Future<void> Function(List<MarkerState>)? prepareExpand,
    required void Function(bool)? onChange,
    required MapCameraPosition? Function() cameraProvider,
    required MarkerOverlayRendererInterface<ActualMarker>? Function()
    rendererProvider,
    required MarkerState? Function(String) sourceStateProvider,
  }) : _geometry = geometry,
       _layout = layout,
       _markerManager = markerManager,
       _renderedMarkerEntities = renderedMarkerEntities,
       _defaultMarkerIcon = defaultMarkerIcon,
       _minZoom = minZoom,
       _markerSizePx = markerSizePx,
       _markerMarginPx = markerMarginPx,
       _prepareExpand = prepareExpand,
       _onChange = onChange,
       _cameraProvider = cameraProvider,
       _rendererProvider = rendererProvider,
       _sourceStateProvider = sourceStateProvider;

  final ClusterGeometry _geometry;
  final SpiderfyLayout _layout;
  final MarkerManager<ActualMarker> _markerManager;
  final Map<String, MarkerEntityInterface<ActualMarker>>
  _renderedMarkerEntities;
  final MarkerIconInterface _defaultMarkerIcon;

  /// これ以上のズームでのみ有効。null なら機能そのものを使わない。
  final double? _minZoom;
  final double _markerSizePx;
  final double _markerMarginPx;

  /// 開く前に呼ばれ、これが返るまで描画を待つ（アイコンの先読み用）。
  final Future<void> Function(List<MarkerState>)? _prepareExpand;

  /// 開いた(true)／閉じた(false)を知らせる。
  final void Function(bool)? _onChange;
  final MapCameraPosition? Function() _cameraProvider;
  final MarkerOverlayRendererInterface<ActualMarker>? Function()
  _rendererProvider;
  final MarkerState? Function(String) _sourceStateProvider;

  final _legsFlow = StateFlowDelegate<List<SpiderfyLeg>>(const []);

  /// 開いている扇の脚。閉じているときは空。[MarkerClusterGroup] がこれを描く。
  StateFlowDelegate<List<SpiderfyLeg>> get legsFlow => _legsFlow;

  final _mutex = Mutex();
  int _token = 0;

  String? _openClusterKey;
  final _entities = <MarkerEntityInterface<ActualMarker>>[];

  /// 設定として spiderfy が有効か（ズーム条件は見ない）。
  bool get isEnabled => _minZoom != null;

  /// クラスタマーカーのクリックを処理する。
  ///
  /// spiderfy が受け取ったとき true。false なら呼び出し側の `onClusterClick`
  /// へ落とす。判定だけ同期で行い、描画は非同期に進む。
  bool tryToggle(MarkerCluster cluster) {
    final minZoom = _minZoom;
    if (minZoom == null) return false;
    final camera = _cameraProvider();
    if (camera == null) return false;
    if (camera.zoom < minZoom) return false;
    final renderer = _rendererProvider();
    if (renderer == null) return false;
    final holder = renderer.holder;

    final clusterKey = (List.of(cluster.markerIds)..sort()).join(',');
    if (_openClusterKey == clusterKey) {
      // 開いているクラスタをもう一度クリックしたら閉じる。
      _token++;
      unawaited(_mutex.withLock(() => _collapseLocked(renderer)));
      return true;
    }

    final members = [
      for (final id in cluster.markerIds)
        if (_sourceStateProvider(id) case final state?) state,
    ];
    if (members.isEmpty) return false;

    // 実際に描かれているクラスタマーカーの位置を中心にする（メンバー平均とは
    // ずれることがあり、ずれたままだと脚がマーカーの根元に集まらない）。
    var centerGeo = _geometry.averagePosition(members);
    for (final entity in _renderedMarkerEntities.values) {
      if (identical(entity.state.extra, cluster)) {
        centerGeo = GeoPoint.from(entity.state.position);
        break;
      }
    }
    final centerPx = holder.toScreenOffset(centerGeo);
    if (centerPx == null) return false;

    final offsets = _layout.compute(
      count: members.length,
      markerSizePx: _markerSizePx,
      marginPx: _markerMarginPx,
      obstacles: _collectObstacles(renderer, centerPx),
    );
    final currentToken = ++_token;
    unawaited(() async {
      await _mutex.withLock(() => _collapseLocked(renderer));
      if (currentToken != _token) return;
      await _open(
        clusterKey: clusterKey,
        members: members,
        centerGeo: centerGeo,
        centerPx: centerPx,
        offsets: offsets,
        renderer: renderer,
        token: currentToken,
      );
    }());
    return true;
  }

  /// 扇の周りに既に描かれているマーカーを、動かせない障害物として集める。
  ///
  /// クリックしたクラスタ自身は除く。代わりに、ピン型アイコンの頭に相当する
  /// 疑似障害物を中心の真上に置く。
  List<Offset> _collectObstacles(
    MarkerOverlayRendererInterface<ActualMarker> renderer,
    Offset centerPx,
  ) {
    final holder = renderer.holder;
    final obstacles = <Offset>[];
    for (final entity in _renderedMarkerEntities.values) {
      final px = holder.toScreenOffset(entity.state.position);
      if (px == null) continue;
      final relX = px.dx - centerPx.dx;
      final relY = px.dy - centerPx.dy;
      final distance = math.sqrt(relX * relX + relY * relY);
      // クリックしたクラスタ自身と、遠すぎるものを無視する。
      if (distance < _SELF_DISTANCE_PX ||
          distance > _OBSTACLE_MAX_DISTANCE_PX) {
        continue;
      }
      obstacles.add(Offset(relX, relY));
    }
    obstacles.add(Offset(0, -(_markerSizePx / 2.0).roundToDouble()));
    return obstacles;
  }

  Future<void> _open({
    required String clusterKey,
    required List<MarkerState> members,
    required GeoPoint centerGeo,
    required Offset centerPx,
    required List<Offset> offsets,
    required MarkerOverlayRendererInterface<ActualMarker> renderer,
    required int token,
  }) async {
    final holder = renderer.holder;
    final clones = <MarkerState>[];
    final legs = <SpiderfyLeg>[];
    for (var index = 0; index < members.length; index++) {
      final member = members[index];
      final screen = Offset(
        centerPx.dx + offsets[index].dx,
        centerPx.dy + offsets[index].dy,
      );
      final geo =
          holder.fromScreenOffsetSync(screen) ??
          await holder.fromScreenOffset(screen);
      if (geo == null) continue;
      clones.add(
        member.copy(
          id: '$_CLONE_ID_PREFIX${member.id}',
          position: geo,
          zIndex: _CLONE_Z_INDEX,
        ),
      );
      legs.add(
        SpiderfyLeg(
          id: '$_LEG_ID_PREFIX${member.id}',
          start: centerGeo,
          end: geo,
        ),
      );
    }
    if (clones.isEmpty) return;

    // アプリ側が開くマーカーの準備（アイコンの先読みなど）を終えるまで、
    // クラスタの表示は変えない。新しい操作や再クラスタが来たら
    // 下のトークン確認で捨てられる。
    final prepare = _prepareExpand;
    if (prepare != null) {
      try {
        await prepare(clones);
      } catch (_) {
        // A failed prepare must not block rendering.
      }
    }

    var opened = false;
    await _mutex.withLock(() async {
      if (token != _token) return;
      final addParams = [
        for (final state in clones)
          MarkerOverlayRendererInterfaceAddParamsInterface(
            state: state,
            bitmapIcon: await bitmapIconOf(state, _defaultMarkerIcon),
          ),
      ];
      final actualMarkers = await renderer.onAdd(addParams);
      for (var index = 0; index < actualMarkers.length; index++) {
        final marker = actualMarkers[index];
        if (marker == null) continue;
        final entity = MarkerEntity<ActualMarker>(
          marker: marker,
          state: addParams[index].state,
          isRendered: true,
        );
        _markerManager.registerEntity(entity);
        _entities.add(entity);
      }
      await renderer.onPostProcess();
      _legsFlow.value = legs;
      _openClusterKey = clusterKey;
      opened = true;
    });
    if (opened) _onChange?.call(true);
  }

  /// 開いている扇を閉じ、進行中の開く処理を無効にする。
  ///
  /// 再クラスタのたびに [MarkerClusterStrategy] が呼ぶ。
  Future<void> invalidateAndCollapse(
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) {
    _token++;
    return _mutex.withLock(() => _collapseLocked(renderer));
  }

  /// [_mutex] を保持した状態で呼ぶこと。
  Future<void> _collapseLocked(
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) async {
    if (_openClusterKey == null && _entities.isEmpty) return;
    _openClusterKey = null;
    _legsFlow.value = const [];
    if (_entities.isNotEmpty) {
      final current = List.of(_entities);
      _entities.clear();
      await renderer.onRemove(current);
      for (final entity in current) {
        _markerManager.removeEntity(entity.state.id);
      }
      await renderer.onPostProcess();
    }
    _onChange?.call(false);
  }

  /// 描画に触れずに状態だけ捨てる。
  ///
  /// [MarkerClusterStrategy.clear] から呼ばれる。あちらは `markerManager`
  /// ごと空にするので、ここでレンダラへ削除を投げる必要はない。
  void reset() {
    _token++;
    _openClusterKey = null;
    _entities.clear();
    _legsFlow.value = const [];
  }

  static const _CLONE_ID_PREFIX = 'spider_';
  static const _LEG_ID_PREFIX = 'spiderleg_';
  static const _CLONE_Z_INDEX = 2000;
  static const _SELF_DISTANCE_PX = 2.0;
  static const _OBSTACLE_MAX_DISTANCE_PX = 300.0;
}
