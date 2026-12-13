import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'cluster_geometry.dart';
import 'cluster_marker_animator.dart';
import 'cluster_planner.dart';
import 'marker_cluster.dart';

/// The bitmap of [state]'s icon, or of [fallback] when it has none.
///
/// Dart icons rasterize asynchronously (`RasterizedMarkerIcon.ready`); until
/// then `toBitmapIcon()` is a transparent placeholder. android-sdk's icons
/// are ready on construction, so Kotlin reads `toBitmapIcon()` directly.
Future<BitmapIcon> bitmapIconOf(
  MarkerState state,
  MarkerIconInterface fallback,
) async {
  final icon = state.icon ?? fallback;
  if (icon is RasterizedMarkerIcon) {
    try {
      await icon.ready;
    } catch (_) {
      // Draw whatever the icon has.
    }
  }
  return icon.toBitmapIcon();
}

/// 計画された最終形（[ClusterPlan] から作られたマーカー列）に、実際の描画を
/// 合わせる部分。
///
/// 追加・更新・削除の差分を取り、アニメーションが要るものは
/// [ClusterMarkerAnimator] に渡す。**どれをクラスタにするかは決めない** —
/// それは [ClusterPlanner] の担当で、ここは「今出ているもの」と
/// 「出したいもの」の差を埋めるだけ。
///
/// android-sdk の `ClusterMarkerRenderer.kt` と同じ差分の取り方。
class ClusterMarkerRenderer<ActualMarker> {
  ClusterMarkerRenderer({
    required ClusterGeometry geometry,
    required ClusterMarkerAnimator<ActualMarker> animator,
    required MarkerManager<ActualMarker> markerManager,
    required Map<String, MarkerEntityInterface<ActualMarker>>
    renderedMarkerEntities,
    required MarkerIconInterface defaultMarkerIcon,
    required int zoomAnimationDurationMillis,
    required bool Function(int) isCurrent,
  }) : _geometry = geometry,
       _animator = animator,
       _markerManager = markerManager,
       _renderedMarkerEntities = renderedMarkerEntities,
       _defaultMarkerIcon = defaultMarkerIcon,
       _zoomAnimationDurationMillis = zoomAnimationDurationMillis,
       _isCurrent = isCurrent;

  final ClusterGeometry _geometry;
  final ClusterMarkerAnimator<ActualMarker> _animator;
  final MarkerManager<ActualMarker> _markerManager;
  final Map<String, MarkerEntityInterface<ActualMarker>>
  _renderedMarkerEntities;
  final MarkerIconInterface _defaultMarkerIcon;
  final int _zoomAnimationDurationMillis;

  /// 呼び出し時のトークンがまだ最新か。古くなったら描画を打ち切る。
  final bool Function(int) _isCurrent;

  /// 描き終えたとき true。新しいカメラ更新に追い越されて途中で止めたときは
  /// false。false の回は画面が計画どおりになっていないので、呼び出し側は
  /// この計画を描き終えたものとして記録してはいけない。
  Future<bool> updateRenderedMarkers({
    required List<MarkerState> desiredStates,
    required MarkerOverlayRendererInterface<ActualMarker> renderer,
    required int token,
    required bool animateTransitions,
    required Map<String, GeoPoint> previousClusterMemberCenters,
    required Map<String, GeoPoint> nextClusterMemberCenters,
  }) async {
    final desiredById = {for (final state in desiredStates) state.id: state};
    final animateZoom = animateTransitions && _zoomAnimationDurationMillis > 0;

    if (!animateZoom) {
      await _removeOrphansBeforeDiff(desiredById.keys.toSet(), renderer);
    }

    final existingById = {
      for (final entity in _markerManager.allEntities())
        entity.state.id: entity,
    };
    final removeIds = existingById.keys
        .where((id) => !desiredById.containsKey(id))
        .toSet();
    final addStates = [
      for (final entry in desiredById.entries)
        if (!existingById.containsKey(entry.key)) entry.value,
    ];
    final updateStates = [
      for (final entry in desiredById.entries)
        if (existingById.containsKey(entry.key)) entry.value,
    ];

    final animatedRemoveEntries = animateZoom
        ? _planAnimatedRemoves(
            removeIds,
            existingById,
            nextClusterMemberCenters,
          )
        : <_AnimatedRemove<ActualMarker>>[];
    final animatedRemoveIds = {
      for (final entry in animatedRemoveEntries) entry.entity.state.id,
    };

    final animatedAddEntries = animateZoom
        ? _planAnimatedAdds(addStates, previousClusterMemberCenters)
        : <_AnimatedAdd>[];
    final animatedAddIds = {
      for (final entry in animatedAddEntries) entry.state.id,
    };

    var didImmediateChange = false;
    if (await _applyImmediateRemoves(
      removeIds.difference(animatedRemoveIds),
      renderer,
    )) {
      didImmediateChange = true;
    }
    final immediateAddStates = [
      for (final state in addStates)
        if (!animatedAddIds.contains(state.id)) state,
    ];
    if (immediateAddStates.isNotEmpty) {
      await addStatesToRenderer(immediateAddStates, renderer);
      didImmediateChange = true;
    }
    if (await _applyUpdates(updateStates, existingById, renderer)) {
      didImmediateChange = true;
    }

    if (didImmediateChange) {
      await renderer.onPostProcess();
    }

    if (!animateZoom ||
        (animatedRemoveEntries.isEmpty && animatedAddEntries.isEmpty)) {
      return true;
    }
    if (!_isCurrent(token)) return false;

    return _runTransitionAnimation(
      animatedAddEntries,
      animatedRemoveEntries,
      renderer,
      token,
    );
  }

  /// アニメーションしない回は、差分を取る前に「消えるもの」を先に消してしまう。
  ///
  /// 先に消しておかないと、同じ ID が再登場したときに前の実マーカーが残り、
  /// 二重に出たまま参照だけ差し替わって回収できなくなる。
  Future<void> _removeOrphansBeforeDiff(
    Set<String> desiredIds,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) async {
    final orphanedEntities = [
      for (final entity in _markerManager.allEntities())
        if (!desiredIds.contains(entity.state.id))
          if (_renderedMarkerEntities[entity.state.id] case final rendered?)
            rendered,
    ];
    if (orphanedEntities.isEmpty) return;
    await renderer.onRemove(orphanedEntities);
    orphanedEntities.forEach(_forgetEntity);
    await renderer.onPostProcess();
  }

  /// 消えるマーカーの行き先を決める。クラスタが消える場合は、
  /// そのメンバーたちの新しい行き先の平均へ吸い込ませる。
  List<_AnimatedRemove<ActualMarker>> _planAnimatedRemoves(
    Set<String> removeIds,
    Map<String, MarkerEntityInterface<ActualMarker>> existingById,
    Map<String, GeoPoint> nextClusterMemberCenters,
  ) {
    final result = <_AnimatedRemove<ActualMarker>>[];
    for (final id in removeIds) {
      final entity = existingById[id];
      if (entity == null) continue;
      GeoPoint? target;
      if (id.startsWith(ClusterPlanner.CLUSTER_ID_PREFIX)) {
        final extra = entity.state.extra;
        final memberIds = extra is MarkerCluster ? extra.markerIds : <String>[];
        if (memberIds.isEmpty) continue;
        final memberTargets = [
          for (final memberId in memberIds)
            if (nextClusterMemberCenters[memberId] case final center?) center,
        ];
        if (memberTargets.isEmpty) continue;
        target = _geometry.averageGeoPoints(memberTargets);
      } else {
        target = nextClusterMemberCenters[id];
        if (target == null) continue;
      }
      result.add(_AnimatedRemove(entity: entity, target: target));
    }
    return result;
  }

  /// 出てくるマーカーの出発点を決める。クラスタなら、前回のメンバー位置の
  /// 平均から広がる。
  List<_AnimatedAdd> _planAnimatedAdds(
    List<MarkerState> addStates,
    Map<String, GeoPoint> previousClusterMemberCenters,
  ) {
    final result = <_AnimatedAdd>[];
    for (final state in addStates) {
      GeoPoint? start;
      if (state.id.startsWith(ClusterPlanner.CLUSTER_ID_PREFIX)) {
        final extra = state.extra;
        final memberIds = extra is MarkerCluster ? extra.markerIds : <String>[];
        if (memberIds.isEmpty) continue;
        final memberStarts = [
          for (final memberId in memberIds)
            if (previousClusterMemberCenters[memberId] case final center?)
              center,
        ];
        if (memberStarts.isEmpty) continue;
        start = _geometry.averageGeoPoints(memberStarts);
      } else {
        start = previousClusterMemberCenters[state.id];
        if (start == null) continue;
      }
      result.add(_AnimatedAdd(state: state, start: start));
    }
    return result;
  }

  Future<bool> _applyImmediateRemoves(
    Set<String> ids,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) async {
    if (ids.isEmpty) return false;
    final removedEntities = [
      for (final id in ids)
        if (_renderedMarkerEntities[id] case final entity?) entity,
    ];
    if (removedEntities.isEmpty) return false;
    await renderer.onRemove(removedEntities);
    removedEntities.forEach(_forgetEntity);
    return true;
  }

  /// 位置や見た目が変わったものだけを `onChange` に載せる（指紋が同じものは
  /// 飛ばす）。
  Future<bool> _applyUpdates(
    List<MarkerState> updateStates,
    Map<String, MarkerEntityInterface<ActualMarker>> existingById,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) async {
    final changeParams =
        <MarkerOverlayRendererInterfaceChangeParamsInterface<ActualMarker>>[];
    final changeEntities = <MarkerEntityInterface<ActualMarker>>[];

    for (final state in updateStates) {
      final prev = existingById[state.id];
      if (prev == null) continue;
      final nextEntity = MarkerEntity<ActualMarker>(
        marker: prev.marker,
        state: state,
        isRendered: true,
      );
      _markerManager.registerEntity(nextEntity);

      if (prev.fingerPrint == state.fingerPrint()) continue;

      changeParams.add(
        MarkerOverlayRendererInterfaceChangeParamsInterface<ActualMarker>(
          current: nextEntity,
          prev: prev,
          bitmapIcon: await bitmapIconOf(state, _defaultMarkerIcon),
        ),
      );
      changeEntities.add(nextEntity);
    }

    if (changeParams.isEmpty) return false;

    final actualMarkers = await renderer.onChange(changeParams);
    for (var index = 0; index < actualMarkers.length; index++) {
      final actual = actualMarkers[index];
      if (actual == null) continue;
      final entity = MarkerEntity<ActualMarker>(
        marker: actual,
        state: changeEntities[index].state,
        isRendered: true,
      );
      _markerManager.registerEntity(entity);
      _renderedMarkerEntities[entity.state.id] = entity;
    }
    return true;
  }

  /// 出発点に置いてから目的地へ動かし、消えるものは動かし終えてから消す。
  ///
  /// 追い越されて途中で止まった場合は、出発点に置いたばかりのマーカーを
  /// 取り下げる（放置すると出発点に取り残される）。最後まで再生できたとき true。
  Future<bool> _runTransitionAnimation(
    List<_AnimatedAdd> animatedAddEntries,
    List<_AnimatedRemove<ActualMarker>> animatedRemoveEntries,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
    int token,
  ) async {
    var animatedStartEntities = <MarkerEntityInterface<ActualMarker>>[];
    if (animatedAddEntries.isNotEmpty) {
      final animatedStartStates = [
        for (final entry in animatedAddEntries)
          entry.state.copy(id: entry.state.id, position: entry.start),
      ];
      animatedStartEntities = await addStatesToRenderer(
        animatedStartStates,
        renderer,
      );
      await renderer.onPostProcess();
    }

    final moves = <AnimatedMove<ActualMarker>>[];
    for (final entry in animatedAddEntries) {
      final entity = _markerManager.getEntity(entry.state.id);
      if (entity == null) continue;
      moves.add(
        AnimatedMove(
          id: entry.state.id,
          start: entry.start,
          end: entry.state.position,
          baseState: entry.state,
          entity: entity,
        ),
      );
    }
    for (final entry in animatedRemoveEntries) {
      moves.add(
        AnimatedMove(
          id: entry.entity.state.id,
          start: entry.entity.state.position,
          end: entry.target,
          baseState: entry.entity.state,
          entity: entry.entity,
        ),
      );
    }

    final completed = await _animator.animate(
      moves,
      renderer,
      _zoomAnimationDurationMillis,
      token,
    );

    if (animatedRemoveEntries.isNotEmpty) {
      // The animator replaced the entities frame by frame; remove what is
      // drawn now.
      await _removeIfStillRendered([
        for (final entry in animatedRemoveEntries)
          _renderedMarkerEntities[entry.entity.state.id] ?? entry.entity,
      ], renderer);
    }
    if (!completed && animatedStartEntities.isNotEmpty) {
      await _removeIfStillRendered([
        for (final entity in animatedStartEntities)
          _renderedMarkerEntities[entity.state.id] ?? entity,
      ], renderer);
    }
    return completed;
  }

  Future<void> _removeIfStillRendered(
    List<MarkerEntityInterface<ActualMarker>> entities,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) async {
    final target = [
      for (final entity in entities)
        if (_renderedMarkerEntities.containsKey(entity.state.id)) entity,
    ];
    if (target.isEmpty) return;
    await renderer.onRemove(target);
    target.forEach(_forgetEntity);
    await renderer.onPostProcess();
  }

  Future<List<MarkerEntityInterface<ActualMarker>>> addStatesToRenderer(
    List<MarkerState> states,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) async {
    if (states.isEmpty) return const [];
    final addedEntities = <MarkerEntityInterface<ActualMarker>>[];
    final addParams = [
      for (final state in states)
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
      _renderedMarkerEntities[entity.state.id] = entity;
      addedEntities.add(entity);
    }
    return addedEntities;
  }

  /// 前のズームで作られたクラスタと、元データから消えたマーカーを取り下げる。
  ///
  /// クラスタ ID にはズームが埋まっているので、ズームが変われば
  /// 前のクラスタは必ず作り直しになる。
  Future<void> cleanupStaleMarkers({
    required double currentZoom,
    required MarkerOverlayRendererInterface<ActualMarker> renderer,
    required bool skipClusterRemoval,
    required bool Function(String) isKnownSourceMarker,
  }) async {
    final currentZoomKey = currentZoom.round();
    final staleEntities = _renderedMarkerEntities.values.where((entity) {
      final id = entity.state.id;
      if (!id.startsWith(ClusterPlanner.CLUSTER_ID_PREFIX)) {
        return !isKnownSourceMarker(id);
      }
      if (skipClusterRemoval) return false;
      final parts = id.split('_');
      if (parts.length < _CLUSTER_ID_PART_COUNT) return false;
      return (int.tryParse(parts[1]) ?? -1) != currentZoomKey;
    }).toList();

    if (staleEntities.isEmpty) return;
    await renderer.onRemove(staleEntities);
    staleEntities.forEach(_forgetEntity);
    await renderer.onPostProcess();
  }

  void _forgetEntity(MarkerEntityInterface<ActualMarker> entity) {
    _renderedMarkerEntities.remove(entity.state.id);
    _markerManager.removeEntity(entity.state.id);
  }

  /// `cluster_{zoom}_{x}_{y}` を `_` で割った要素数。
  static const _CLUSTER_ID_PART_COUNT = 4;
}

class _AnimatedAdd {
  const _AnimatedAdd({required this.state, required this.start});

  final MarkerState state;
  final GeoPoint start;
}

class _AnimatedRemove<ActualMarker> {
  const _AnimatedRemove({required this.entity, required this.target});

  final MarkerEntityInterface<ActualMarker> entity;
  final GeoPoint target;
}
