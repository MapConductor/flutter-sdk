import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/widgets.dart';

/// Projects a map point to the map view's logical pixels (the provider's
/// `holder.toScreenOffsetAsync`); null when it cannot.
typedef ScreenProjection = Future<Offset?> Function(GeoPointInterface point);

/// The bubbles of one map, as `MapViewBinder` hands them: the map view makes
/// one, passes it to `bindOverlays(infoBubbles: ...)` and shows it with an
/// [InfoBubbleLayer]. ios-sdk's `InfoBubbleOverlayCoordinator`; on android
/// `MapViewBase` reads `bubbleFlow` itself.
///
/// The map view calls [updateAllLayouts] when the camera moves and
/// [updateCamera] with the camera it read.
class InfoBubbleLayerHost extends ChangeNotifier implements InfoBubbleHost {
  List<InfoBubbleEntry> _entries = const [];
  MarkerDrawOrderFrame _frame = MarkerDrawOrderFrame.NorthUp;

  /// The bubbles shown now, in the order they were declared.
  List<InfoBubbleEntry> get entries => _entries;

  /// [entries] back to front, each stacked as the marker it belongs to
  /// ([sortInfoBubblesForStacking]) with the camera's heading and longitude.
  /// The marker's zIndex is read here, so the order follows it.
  List<InfoBubbleEntry> get stackedEntries => sortInfoBubblesForStacking(
        _entries,
        headingDegrees: _frame.headingDegrees,
        originLongitude: _frame.originLongitude,
      );

  /// The camera the bubbles are stacked with: the markers' heading
  /// (`CameraBearing.toNativeHeading`) and the camera's longitude, as
  /// `MarkerDrawOrderTracker` takes them. Restacks when they changed as much
  /// as the markers would.
  void updateCamera(MapCameraPosition camera) {
    final next = MarkerDrawOrderFrame(
      headingDegrees: CameraBearing.toNativeHeading(camera.bearing),
      originLongitude: camera.position.longitude,
    );
    if (!next.differsEnoughFrom(_frame)) return;
    _frame = next;
    if (_entries.isNotEmpty) notifyListeners();
  }

  /// Bumped whenever the bubbles have to be placed again.
  int _layout = 0;
  final _moved = <String, int>{};

  @override
  void syncInfoBubbles(List<InfoBubbleEntry> entries) {
    _entries = entries;
    notifyListeners();
  }

  @override
  void updateInfoBubblePosition(String id) {
    if (!_entries.any((entry) => entry.id == id)) return;
    _moved[id] = (_moved[id] ?? 0) + 1;
    notifyListeners();
  }

  @override
  void updateAllLayouts() {
    if (_entries.isEmpty) return;
    _layout++;
    notifyListeners();
  }

  @override
  void unbind() {
    _entries = const [];
    _moved.clear();
    notifyListeners();
  }

  /// Changes when the bubble with [id] has to be placed again.
  int _revisionOf(String id) => _layout + (_moved[id] ?? 0);
}

/// Shows the bubbles of [host] over the map, each with its tail on its
/// marker (`infoBubbleOffset`, the same placement as android's
/// `InfoBubbleOverlay`), stacked as their markers are
/// ([InfoBubbleLayerHost.stackedEntries]). Lay it over the native map in a [Stack] the size of
/// the map; taps outside a bubble reach the map.
class InfoBubbleLayer extends StatelessWidget {
  const InfoBubbleLayer({
    super.key,
    required this.host,
    required this.project,
  });

  final InfoBubbleLayerHost host;
  final ScreenProjection project;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: ListenableBuilder(
          listenable: host,
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            children: [
              for (final entry in host.stackedEntries)
                _PlacedBubble(
                  key: ValueKey(entry.id),
                  entry: entry,
                  revision: host._revisionOf(entry.id),
                  project: project,
                ),
            ],
          ),
        ),
      );
}

class _PlacedBubble extends StatefulWidget {
  const _PlacedBubble({
    required super.key,
    required this.entry,
    required this.revision,
    required this.project,
  });

  final InfoBubbleEntry entry;
  final int revision;
  final ScreenProjection project;

  @override
  State<_PlacedBubble> createState() => _PlacedBubbleState();
}

class _PlacedBubbleState extends State<_PlacedBubble> {
  Offset? _point;
  bool _projecting = false;
  bool _again = false;

  @override
  void initState() {
    super.initState();
    _place();
  }

  @override
  void didUpdateWidget(_PlacedBubble old) {
    super.didUpdateWidget(old);
    if (old.revision != widget.revision ||
        !identical(old.entry, widget.entry)) {
      _place();
    }
  }

  /// Projects the bubble's point. One projection at a time: a request while
  /// one is out runs once more after it, with the newest position.
  void _place() {
    if (_projecting) {
      _again = true;
      return;
    }
    _projecting = true;
    unawaited(_project());
  }

  Future<void> _project() async {
    try {
      do {
        _again = false;
        Offset? point;
        try {
          point = await widget.project(widget.entry.positionProvider());
        } catch (_) {
          point = null;
        }
        if (!mounted) return;
        if (point != _point) setState(() => _point = point);
      } while (_again && mounted);
    } finally {
      _projecting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = _point;
    // Not shown until projected: it would show at the corner first.
    if (point == null) return const SizedBox.shrink();
    return CustomSingleChildLayout(
      delegate: _BubbleDelegate(point, widget.entry),
      child: widget.entry.content as Widget,
    );
  }
}

class _BubbleDelegate extends SingleChildLayoutDelegate {
  _BubbleDelegate(this.point, this.entry);

  final Offset point;
  final InfoBubbleEntry entry;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final icon = entry.icon;
    if (icon == null) {
      // A bare position: the tail on the point.
      return infoBubbleOffset(
        position: point,
        iconSize: Size.zero,
        iconAnchor: const Offset(0.5, 0.5),
        infoAnchor: const Offset(0.5, 0.5),
        tailOffset: entry.tailOffset,
        bubbleSize: childSize,
      );
    }
    // anchor / infoAnchor are ratios of the icon as drawn (the default icon
    // can be wider than the pin, for its label).
    final side = icon.iconSize * icon.scale;
    final extent = MarkerIconExtent.ratio(icon);
    return infoBubbleOffset(
      position: point,
      iconSize: Size(side * extent.width, side * extent.height),
      iconAnchor: icon.anchor,
      infoAnchor: icon.infoAnchor,
      tailOffset: entry.tailOffset,
      bubbleSize: childSize,
    );
  }

  @override
  bool shouldRelayout(_BubbleDelegate old) =>
      old.point != point ||
      old.entry.tailOffset != entry.tailOffset ||
      !identical(old.entry.icon, entry.icon);
}
