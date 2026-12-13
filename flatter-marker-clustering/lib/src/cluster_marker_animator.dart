import 'dart:async';
import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'cluster_geometry.dart';

/// アニメーションで動かす 1 件分。[entity] は 1 フレームごとに差し替わる。
class AnimatedMove<ActualMarker> {
  AnimatedMove({
    required this.id,
    required this.start,
    required this.end,
    required this.baseState,
    required this.entity,
  });

  final String id;
  final GeoPointInterface start;
  final GeoPointInterface end;
  final MarkerState baseState;
  MarkerEntityInterface<ActualMarker> entity;
}

/// ズーム／パン時にクラスタとメンバーの間をマーカーが移動するアニメーション。
///
/// フレームごとに `onChange` + `onPostProcess` を呼ぶだけで、どのマーカーを
/// どこへ動かすかは [ClusterMarkerRenderer] が決める。
///
/// **件数でフレームレートを落とす**のが要点。数百件を 60fps で動かすと
/// `onChange` が間に合わずカクつくので、件数に応じて 60/30/8/4fps へ落とす。
///
/// android-sdk の `ClusterMarkerAnimator.kt` と同じ段階分け。
class ClusterMarkerAnimator<ActualMarker> {
  ClusterMarkerAnimator({
    required ClusterGeometry geometry,
    required MarkerManager<ActualMarker> markerManager,
    required Map<String, MarkerEntityInterface<ActualMarker>>
    renderedMarkerEntities,
    required MarkerIconInterface defaultMarkerIcon,
    required bool Function(int) isCurrent,
  }) : _geometry = geometry,
       _markerManager = markerManager,
       _renderedMarkerEntities = renderedMarkerEntities,
       _defaultMarkerIcon = defaultMarkerIcon,
       _isCurrent = isCurrent;

  final ClusterGeometry _geometry;
  final MarkerManager<ActualMarker> _markerManager;
  final Map<String, MarkerEntityInterface<ActualMarker>>
  _renderedMarkerEntities;
  final MarkerIconInterface _defaultMarkerIcon;

  /// 呼び出し時のトークンがまだ最新か。古くなったらアニメーションを打ち切る。
  final bool Function(int) _isCurrent;

  /// [moves] を [durationMillis] かけて動かす。
  ///
  /// 最後まで再生できたとき true。新しいカメラ更新に追い越されて途中で
  /// 止めたときは false（呼び出し側が後始末する）。
  Future<bool> animate(
    List<AnimatedMove<ActualMarker>> moves,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
    int durationMillis,
    int token,
  ) async {
    if (moves.isEmpty) return true;
    final frameMillis = _animationFrameMillis(moves.length);
    final steps = math.max(
      1,
      (durationMillis + frameMillis - 1) ~/ frameMillis,
    );
    final stepDelayMillis = steps <= 1
        ? durationMillis
        : math.max(1, durationMillis ~/ steps);

    final bitmapIcons = [
      for (final move in moves)
        (move.baseState.icon ?? _defaultMarkerIcon).toBitmapIcon(),
    ];
    final nextEntities = List<MarkerEntityInterface<ActualMarker>?>.filled(
      moves.length,
      null,
    );
    final changeParams = [
      for (var index = 0; index < moves.length; index++)
        _MutableChangeParams<ActualMarker>(
          current: moves[index].entity,
          prev: moves[index].entity,
          bitmapIcon: bitmapIcons[index],
        ),
    ];

    for (var step = 1; step <= steps; step++) {
      if (!_isCurrent(token)) return false;
      final t = step / steps;
      for (var index = 0; index < moves.length; index++) {
        final move = moves[index];
        final position = _geometry.interpolatePosition(move.start, move.end, t);
        final prevEntity = move.entity;
        final nextState = move.baseState.copy(
          id: move.baseState.id,
          position: position,
        );
        final nextEntity = MarkerEntity<ActualMarker>(
          marker: prevEntity.marker,
          state: nextState,
          isRendered: true,
        );
        nextEntities[index] = nextEntity;
        changeParams[index].prev = prevEntity;
        changeParams[index].current = nextEntity;
      }

      final actualMarkers = await renderer.onChange([
        for (final params in changeParams) params.freeze(),
      ]);
      for (var index = 0; index < actualMarkers.length; index++) {
        final nextEntity = nextEntities[index];
        if (nextEntity == null) continue;
        final fallbackMarker = nextEntity.marker;
        nextEntity.marker = actualMarkers[index] ?? fallbackMarker;
        _markerManager.updateEntity(nextEntity);
        _renderedMarkerEntities[nextEntity.state.id] = nextEntity;
        moves[index].entity = nextEntity;
      }
      await renderer.onPostProcess();

      if (step < steps) {
        await Future<void>.delayed(Duration(milliseconds: stepDelayMillis));
      }
    }
    return true;
  }

  int _animationFrameMillis(int moveCount) {
    if (moveCount < 50) return _ANIMATION_FRAME_MILLIS_60_FPS;
    if (moveCount < 100) return _ANIMATION_FRAME_MILLIS_30_FPS;
    if (moveCount < 300) return _ANIMATION_FRAME_MILLIS_8_FPS;
    return _ANIMATION_FRAME_MILLIS_4_FPS;
  }

  static const _ANIMATION_FRAME_MILLIS_60_FPS = 16;
  static const _ANIMATION_FRAME_MILLIS_30_FPS = 33;
  static const _ANIMATION_FRAME_MILLIS_8_FPS = 125;
  static const _ANIMATION_FRAME_MILLIS_4_FPS = 250;
}

/// フレームごとに中身を差し替えて使い回す変更パラメータ。
///
/// Dart の `MarkerOverlayRendererInterfaceChangeParamsInterface` は不変の
/// クラスなので、渡すときに [freeze] で写す（android-sdk はインターフェースを
/// 可変のまま実装している）。
class _MutableChangeParams<ActualMarker> {
  _MutableChangeParams({
    required this.current,
    required this.prev,
    required this.bitmapIcon,
  });

  MarkerEntityInterface<ActualMarker> current;
  MarkerEntityInterface<ActualMarker> prev;
  final BitmapIcon bitmapIcon;

  MarkerOverlayRendererInterfaceChangeParamsInterface<ActualMarker> freeze() =>
      MarkerOverlayRendererInterfaceChangeParamsInterface<ActualMarker>(
        current: current,
        prev: prev,
        bitmapIcon: bitmapIcon,
      );
}
