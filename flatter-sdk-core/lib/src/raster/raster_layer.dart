import '../overlay_collector.dart';
import '../overlay_value_hash.dart';
import '../state_mutation_signal.dart';
import 'raster_layer_source.dart';

// A private tear-off distinguishes an omitted handler from explicit null.
void _omittedHandler(Object _) {}

typedef OnRasterLayerAddedHandler = void Function(RasterLayerState);
typedef OnRasterLayerEventHandler = void Function(RasterLayerEvent);

enum _CopyArgument { omitted }

class RasterLayerState implements ComponentState {
  RasterLayerState({
    required RasterLayerSource source,
    double opacity = 1,
    bool visible = true,
    int zIndex = 0,
    String userAgent = DEFAULT_USER_AGENT,
    bool debug = false,
    String? id,
    Map<String, String>? extraHeaders,
    this.onAdded,
  })  : id = id ??
            combineOverlayHashes([
              source.hashCode,
              overlayFloatHash(opacity),
              overlayValueHash(visible),
              overlayValueHash(debug),
              _headersHash(extraHeaders),
            ]).toString(),
        _source = source,
        _opacity = opacity,
        _visible = visible,
        _zIndex = zIndex,
        _userAgent = userAgent,
        _debug = debug,
        _extraHeaders = extraHeaders;

  static const DEFAULT_USER_AGENT =
      'MapConductor/RasterLayerAgent(https://mapconductor.com)';

  @override
  final String id;
  @override
  final mutations = StateMutationSignal();

  RasterLayerSource _source;
  double _opacity;
  bool _visible;
  int _zIndex;
  String _userAgent;
  bool _debug;
  Map<String, String>? _extraHeaders;
  OnRasterLayerAddedHandler? onAdded;

  RasterLayerSource get source => _source;
  set source(RasterLayerSource value) {
    if (_source == value) return;
    _source = value;
    mutations.notifyMutated();
  }

  double get opacity => _opacity;
  set opacity(double value) {
    if (_opacity == value) return;
    _opacity = value;
    mutations.notifyMutated();
  }

  bool get visible => _visible;
  set visible(bool value) {
    if (_visible == value) return;
    _visible = value;
    mutations.notifyMutated();
  }

  int get zIndex => _zIndex;
  set zIndex(int value) {
    if (_zIndex == value) return;
    _zIndex = value;
    mutations.notifyMutated();
  }

  String get userAgent => _userAgent;
  set userAgent(String value) {
    if (_userAgent == value) return;
    _userAgent = value;
    mutations.notifyMutated();
  }

  bool get debug => _debug;
  set debug(bool value) {
    if (_debug == value) return;
    _debug = value;
    mutations.notifyMutated();
  }

  Map<String, String>? get extraHeaders => _extraHeaders;
  set extraHeaders(Map<String, String>? value) {
    final old = _extraHeaders;
    if (identical(old, value) ||
        (old != null &&
            value != null &&
            old.length == value.length &&
            old.entries.every((entry) => value[entry.key] == entry.value)))
      return;
    _extraHeaders = value;
    mutations.notifyMutated();
  }

  RasterLayerState copy({
    RasterLayerSource? source,
    double? opacity,
    bool? visible,
    int? zIndex,
    bool? debug,
    String? userAgent,
    Object? id = _CopyArgument.omitted,
    Object? extraHeaders = _CopyArgument.omitted,
    OnRasterLayerAddedHandler? onAdded = _omittedHandler,
  }) =>
      RasterLayerState(
        source: source ?? this.source,
        opacity: opacity ?? this.opacity,
        visible: visible ?? this.visible,
        zIndex: zIndex ?? this.zIndex,
        debug: debug ?? this.debug,
        userAgent: userAgent ?? this.userAgent,
        id: identical(id, _CopyArgument.omitted) ? this.id : id as String?,
        extraHeaders: identical(extraHeaders, _CopyArgument.omitted)
            ? this.extraHeaders
            : extraHeaders as Map<String, String>?,
        onAdded: identical(onAdded, _omittedHandler) ? this.onAdded : onAdded,
      );

  @override
  bool operator ==(Object other) =>
      other is RasterLayerState && hashCode == other.hashCode;

  @override
  int get hashCode => combineOverlayHashes([
        source.hashCode,
        overlayFloatHash(opacity),
        overlayValueHash(visible),
        zIndex,
        overlayValueHash(debug),
        _headersHash(extraHeaders),
        overlayValueHash(userAgent),
      ]);

  RasterLayerFingerPrint fingerPrint() => RasterLayerFingerPrint(
        id: overlayValueHash(id),
        source: source.hashCode,
        opacity: overlayFloatHash(opacity),
        visible: overlayValueHash(visible),
        zIndex: zIndex,
        userAgent: overlayValueHash(userAgent),
        debug: overlayValueHash(debug),
        extra: _headersHash(extraHeaders),
      );
}

int _headersHash(Map<String, String>? headers) => headers == null
    ? 0
    : signedInt32(headers.entries.fold(
        0,
        (hash, entry) =>
            hash +
            (overlayValueHash(entry.key) ^ overlayValueHash(entry.value))));

class RasterLayerEvent {
  const RasterLayerEvent({required this.state});
  final RasterLayerState state;
}

class RasterLayerFingerPrint {
  const RasterLayerFingerPrint(
      {required this.id,
      required this.source,
      required this.opacity,
      required this.visible,
      required this.zIndex,
      required this.userAgent,
      required this.debug,
      required this.extra});
  final int id;
  final int source;
  final int opacity;
  final int visible;
  final int zIndex;
  final int userAgent;
  final int debug;
  final int extra;
  @override
  bool operator ==(Object other) =>
      other is RasterLayerFingerPrint &&
      id == other.id &&
      source == other.source &&
      opacity == other.opacity &&
      visible == other.visible &&
      zIndex == other.zIndex &&
      userAgent == other.userAgent &&
      debug == other.debug &&
      extra == other.extra;
  @override
  int get hashCode => Object.hash(
      id, source, opacity, visible, zIndex, userAgent, debug, extra);
}
