import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/foundation.dart';

import 'marker_cluster.dart';
import 'marker_cluster_strategy.dart';

/// The spiderfy leg colour when none is given (android-sdk `Color(0xFF666666)`).
const DEFAULT_SPIDERFY_LEG_COLOR = Color(0xFF666666);

/// The spiderfy leg width in logical px (android-sdk `1.5.dp`).
const DEFAULT_SPIDERFY_LEG_WIDTH = 1.5;

/// android-sdk の `MarkerClusterGroupState`。
///
/// Kotlin の各プロパティは Compose の `mutableStateOf` で、書き換えると
/// 再コンポーズされる。Dart では [ChangeNotifier] で、書き換えると
/// [MarkerClusterGroup] が地図の content を走らせ直す（ストラテジに効く
/// 値が変わればストラテジを作り直す）。色は `Color`、幅（Kotlin の `Dp`）は
/// 論理 px の `double`、時間はミリ秒の `int`。
class MarkerClusterGroupState extends ChangeNotifier {
  MarkerClusterGroupState({
    double clusterRadiusPx = MarkerClusterStrategy.DEFAULT_CLUSTER_RADIUS_PX,
    int minClusterSize = MarkerClusterStrategy.DEFAULT_MIN_CLUSTER_SIZE,
    double expandMargin = MarkerClusterStrategy.DEFAULT_EXPAND_MARGIN,
    MarkerIconInterface Function(int) clusterIconProvider =
        MarkerClusterStrategy.DEFAULT_ICON_PROVIDER,
    void Function(MarkerCluster)? onClusterClick,
    Future<void> Function(List<MarkerState>)? prepareExpand,
    double? spiderfyMinZoom,
    double spiderfyMarkerSizePx =
        MarkerClusterStrategy.DEFAULT_SPIDERFY_MARKER_SIZE_PX,
    double spiderfyMarkerMarginPx =
        MarkerClusterStrategy.DEFAULT_SPIDERFY_MARKER_MARGIN_PX,
    Color spiderfyLegColor = DEFAULT_SPIDERFY_LEG_COLOR,
    double spiderfyLegWidth = DEFAULT_SPIDERFY_LEG_WIDTH,
    void Function(bool)? onSpiderfyChange,
    bool enableZoomAnimation = false,
    bool enablePanAnimation = false,
    int zoomAnimationDurationMillis =
        MarkerClusterStrategy.DEFAULT_ZOOM_ANIMATION_DURATION_MILLIS,
    bool debugHullPolygons = false,
    int cameraIdleDebounceMillis =
        MarkerClusterStrategy.DEFAULT_CAMERA_DEBOUNCE_MILLIS,
    double tileSize = MarkerClusterStrategy.DEFAULT_TILE_SIZE,
  }) : _clusterRadiusPx = clusterRadiusPx,
       _minClusterSize = minClusterSize,
       _expandMargin = expandMargin,
       _clusterIconProvider = clusterIconProvider,
       _onClusterClick = onClusterClick,
       _prepareExpand = prepareExpand,
       _spiderfyMinZoom = spiderfyMinZoom,
       _spiderfyMarkerSizePx = spiderfyMarkerSizePx,
       _spiderfyMarkerMarginPx = spiderfyMarkerMarginPx,
       _spiderfyLegColor = spiderfyLegColor,
       _spiderfyLegWidth = spiderfyLegWidth,
       _onSpiderfyChange = onSpiderfyChange,
       _enableZoomAnimation = enableZoomAnimation,
       _enablePanAnimation = enablePanAnimation,
       _zoomAnimationDurationMillis = zoomAnimationDurationMillis,
       _debugHullPolygons = debugHullPolygons,
       _cameraIdleDebounceMillis = cameraIdleDebounceMillis,
       _tileSize = tileSize;

  double _clusterRadiusPx;
  double get clusterRadiusPx => _clusterRadiusPx;
  set clusterRadiusPx(double value) {
    if (value == _clusterRadiusPx) return;
    _clusterRadiusPx = value;
    notifyListeners();
  }

  int _minClusterSize;
  int get minClusterSize => _minClusterSize;
  set minClusterSize(int value) {
    if (value == _minClusterSize) return;
    _minClusterSize = value;
    notifyListeners();
  }

  double _expandMargin;
  double get expandMargin => _expandMargin;
  set expandMargin(double value) {
    if (value == _expandMargin) return;
    _expandMargin = value;
    notifyListeners();
  }

  MarkerIconInterface Function(int) _clusterIconProvider;
  MarkerIconInterface Function(int) get clusterIconProvider =>
      _clusterIconProvider;
  set clusterIconProvider(MarkerIconInterface Function(int) value) {
    if (value == _clusterIconProvider) return;
    _clusterIconProvider = value;
    notifyListeners();
  }

  void Function(MarkerCluster)? _onClusterClick;
  void Function(MarkerCluster)? get onClusterClick => _onClusterClick;
  set onClusterClick(void Function(MarkerCluster)? value) {
    if (value == _onClusterClick) return;
    _onClusterClick = value;
    notifyListeners();
  }

  Future<void> Function(List<MarkerState>)? _prepareExpand;
  Future<void> Function(List<MarkerState>)? get prepareExpand => _prepareExpand;
  set prepareExpand(Future<void> Function(List<MarkerState>)? value) {
    if (value == _prepareExpand) return;
    _prepareExpand = value;
    notifyListeners();
  }

  double? _spiderfyMinZoom;
  double? get spiderfyMinZoom => _spiderfyMinZoom;
  set spiderfyMinZoom(double? value) {
    if (value == _spiderfyMinZoom) return;
    _spiderfyMinZoom = value;
    notifyListeners();
  }

  double _spiderfyMarkerSizePx;
  double get spiderfyMarkerSizePx => _spiderfyMarkerSizePx;
  set spiderfyMarkerSizePx(double value) {
    if (value == _spiderfyMarkerSizePx) return;
    _spiderfyMarkerSizePx = value;
    notifyListeners();
  }

  double _spiderfyMarkerMarginPx;
  double get spiderfyMarkerMarginPx => _spiderfyMarkerMarginPx;
  set spiderfyMarkerMarginPx(double value) {
    if (value == _spiderfyMarkerMarginPx) return;
    _spiderfyMarkerMarginPx = value;
    notifyListeners();
  }

  Color _spiderfyLegColor;
  Color get spiderfyLegColor => _spiderfyLegColor;
  set spiderfyLegColor(Color value) {
    if (value == _spiderfyLegColor) return;
    _spiderfyLegColor = value;
    notifyListeners();
  }

  double _spiderfyLegWidth;
  double get spiderfyLegWidth => _spiderfyLegWidth;
  set spiderfyLegWidth(double value) {
    if (value == _spiderfyLegWidth) return;
    _spiderfyLegWidth = value;
    notifyListeners();
  }

  void Function(bool)? _onSpiderfyChange;
  void Function(bool)? get onSpiderfyChange => _onSpiderfyChange;
  set onSpiderfyChange(void Function(bool)? value) {
    if (value == _onSpiderfyChange) return;
    _onSpiderfyChange = value;
    notifyListeners();
  }

  bool _enableZoomAnimation;
  bool get enableZoomAnimation => _enableZoomAnimation;
  set enableZoomAnimation(bool value) {
    if (value == _enableZoomAnimation) return;
    _enableZoomAnimation = value;
    notifyListeners();
  }

  bool _enablePanAnimation;
  bool get enablePanAnimation => _enablePanAnimation;
  set enablePanAnimation(bool value) {
    if (value == _enablePanAnimation) return;
    _enablePanAnimation = value;
    notifyListeners();
  }

  int _zoomAnimationDurationMillis;
  int get zoomAnimationDurationMillis => _zoomAnimationDurationMillis;
  set zoomAnimationDurationMillis(int value) {
    if (value == _zoomAnimationDurationMillis) return;
    _zoomAnimationDurationMillis = value;
    notifyListeners();
  }

  bool _debugHullPolygons;
  bool get debugHullPolygons => _debugHullPolygons;
  set debugHullPolygons(bool value) {
    if (value == _debugHullPolygons) return;
    _debugHullPolygons = value;
    notifyListeners();
  }

  int _cameraIdleDebounceMillis;
  int get cameraIdleDebounceMillis => _cameraIdleDebounceMillis;
  set cameraIdleDebounceMillis(int value) {
    if (value == _cameraIdleDebounceMillis) return;
    _cameraIdleDebounceMillis = value;
    notifyListeners();
  }

  double _tileSize;
  double get tileSize => _tileSize;
  set tileSize(double value) {
    if (value == _tileSize) return;
    _tileSize = value;
    notifyListeners();
  }
}
