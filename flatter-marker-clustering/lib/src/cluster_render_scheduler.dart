import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/foundation.dart';

import 'cluster_geometry.dart';

typedef ClusterRenderCallback<ActualMarker> =
    Future<void> Function(
      MapCameraPosition cameraPosition,
      GeoRectBounds viewport,
      MarkerOverlayRendererInterface<ActualMarker> renderer,
      int token,
    );

/// 「いつ再クラスタするか」だけを持つ部分。何をどう描くかは知らない。
///
/// カメラは 1 回の操作で何十回もイベントを出すので、そのたびに数千件の
/// クラスタリングを走らせるわけにいかない。ここでは 2 段構えで抑えている:
///
/// 1. **デバウンス** — 最後のカメライベントから debounceMillis 静まるまで待つ。
/// 2. **最新だけ残す要求** — 待っている間に新しい要求が来たら古い方を捨てる
///    （Kotlin の CONFLATED なチャネル）。途中の状態を描いても一瞬で
///    上書きされるだけなので、最新だけ処理すれば足りる。
///
/// 発行したトークンより新しいものが出ていれば、途中の処理はいつでも
/// 打ち切ってよい（[isCurrent] を各所で確認している）。
///
/// android-sdk の `ClusterRenderScheduler.kt` と同じ throttle 方針。
class ClusterRenderScheduler<ActualMarker> {
  ClusterRenderScheduler({
    required ClusterGeometry geometry,
    required int debounceMillis,
    required ClusterRenderCallback<ActualMarker> onRender,
  }) : _geometry = geometry,
       _debounceMillis = debounceMillis,
       _onRender = onRender;

  final ClusterGeometry _geometry;
  final int _debounceMillis;

  /// 実際のクラスタリングと描画。この中で [isCurrent] を見て打ち切ってよい。
  final ClusterRenderCallback<ActualMarker> _onRender;

  int _updateToken = 0;
  _RenderRequest<ActualMarker>? _request;
  Future<void>? _worker;
  Timer? _debounceJob;
  bool _isRendering = false;
  bool _disposed = false;

  MapCameraPosition? _lastCameraPosition;
  MapCameraPosition? get lastCameraPosition => _lastCameraPosition;
  MarkerOverlayRendererInterface<ActualMarker>? _lastRenderer;
  MarkerOverlayRendererInterface<ActualMarker>? get lastRenderer =>
      _lastRenderer;
  GeoRectBounds? _lastKnownViewport;
  GeoRectBounds? get lastKnownViewport => _lastKnownViewport;
  double? _lastKnownViewportZoom;

  /// 直近に実際に使ったビューポート。カメラ更新が来ていないときの再描画に使う。
  GeoRectBounds? lastUsedViewport;

  int get currentToken => _updateToken;

  int nextToken() => ++_updateToken;

  bool isCurrent(int token) => token == _updateToken;

  void onCameraChanged(
    MapCameraPosition cameraPosition,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) {
    _lastCameraPosition = cameraPosition;
    final bounds = cameraPosition.visibleRegion?.bounds;
    if (bounds != null) {
      _lastKnownViewport = bounds;
      _lastKnownViewportZoom = cameraPosition.zoom;
    }
    _lastRenderer = renderer;
    final token = ++_updateToken;
    // 描画中のジョブは切らない。切ると描きかけのまま残る。
    if ((_debounceJob?.isActive ?? false) && !_isRendering) {
      _debounceJob?.cancel();
    }
    _debounceJob = Timer(
      Duration(milliseconds: _debounceMillis > 0 ? _debounceMillis : 0),
      () {
        if (token != _updateToken) return;
        final currentCamera = _lastCameraPosition;
        if (currentCamera == null) return;
        // visibleRegion が取れないプロバイダでは直前のビューポートから
        // 推定する。詳細は [ClusterGeometry.estimateViewport]。
        final viewport =
            currentCamera.visibleRegion?.bounds ??
            _geometry.estimateViewport(
              zoom: currentCamera.zoom,
              center: currentCamera.position,
              lastKnownViewport: _lastKnownViewport,
              lastKnownViewportZoom: _lastKnownViewportZoom,
            );
        if (viewport == null) return;
        final currentRenderer = _lastRenderer;
        if (currentRenderer == null) return;
        enqueue(currentCamera, viewport, currentRenderer, token);
      },
    );
  }

  void enqueue(
    MapCameraPosition cameraPosition,
    GeoRectBounds viewport,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
    int token,
  ) {
    if (_disposed) return;
    _request = _RenderRequest(
      cameraPosition: cameraPosition,
      viewport: viewport,
      renderer: renderer,
      token: token,
    );
    _startWorkerIfNeeded();
  }

  void _startWorkerIfNeeded() {
    if (_worker != null) return;
    _worker = _work();
  }

  Future<void> _work() async {
    // Let the caller finish its turn first, like a launched coroutine.
    await Future<void>.value();
    try {
      while (!_disposed) {
        final request = _request;
        if (request == null) break;
        _request = null;
        _isRendering = true;
        try {
          await _onRender(
            request.cameraPosition,
            request.viewport,
            request.renderer,
            request.token,
          );
        } catch (error, stack) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stack,
              library: 'flatter_marker_clustering',
              context: ErrorDescription('while clustering markers'),
            ),
          );
        } finally {
          _isRendering = false;
        }
      }
    } finally {
      _worker = null;
    }
  }

  /// カメラの記憶だけを捨てる。動いているワーカーは残す（次の要求で再利用する）。
  void reset() {
    _lastCameraPosition = null;
    _lastKnownViewport = null;
    _lastKnownViewportZoom = null;
    lastUsedViewport = null;
  }

  /// Stops the timer and drops pending work. A Dart addition: a Kotlin
  /// strategy's scope lives as long as the strategy object; a Dart timer
  /// would keep firing after the group left the map.
  void dispose() {
    _disposed = true;
    _updateToken++;
    _debounceJob?.cancel();
    _debounceJob = null;
    _request = null;
  }
}

class _RenderRequest<ActualMarker> {
  const _RenderRequest({
    required this.cameraPosition,
    required this.viewport,
    required this.renderer,
    required this.token,
  });

  final MapCameraPosition cameraPosition;
  final GeoRectBounds viewport;
  final MarkerOverlayRendererInterface<ActualMarker> renderer;
  final int token;
}
