part of '../../../main.dart';

/// android-sdk example-app の `MarkerClusterMapComponent`。
class MarkerClusterMapComponent extends StatefulWidget {
  const MarkerClusterMapComponent({
    super.key,
    required this.mapViewState,
    required this.selectedMarker,
    this.clusterGroupState,
    this.markers = const [],
    this.onMapLoaded,
    this.onMapClick,
    this.onInfoWndClick,
  });

  final MapLibreViewState mapViewState;
  final MarkerState? selectedMarker;
  final MarkerClusterGroupState? clusterGroupState;
  final List<MarkerState> markers;
  final void Function(MapLibreViewState)? onMapLoaded;
  final void Function(GeoPoint)? onMapClick;
  final void Function(PostOffice)? onInfoWndClick;

  @override
  State<MarkerClusterMapComponent> createState() =>
      MarkerClusterMapComponentState();
}

class MarkerClusterMapComponentState extends State<MarkerClusterMapComponent> {
  MapLibreViewController? controller;
  Object? error;
  Offset? anchor;
  int _revision = 0;
  late final _defaultClusterGroupState = MarkerClusterGroupState(
    enableZoomAnimation: true,
    enablePanAnimation: true,
  );

  @override
  void didUpdateWidget(MarkerClusterMapComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.selectedMarker, widget.selectedMarker)) {
      unawaited(_project());
    }
  }

  @override
  void dispose() {
    _defaultClusterGroupState.dispose();
    super.dispose();
  }

  Future<void> _project() async {
    final marker = widget.selectedMarker;
    final token = ++_revision;
    final c = controller;
    if (marker == null || c == null) {
      if (mounted) setState(() => anchor = null);
      return;
    }
    final p = await c.holder.toScreenOffsetAsync(marker.position);
    if (mounted && token == _revision) setState(() => anchor = p);
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selectedMarker;
    final selectedPostOffice = selected?.extra;
    return Stack(
      fit: StackFit.expand,
      children: [
        MapLibreMapView(
          state: widget.mapViewState,
          onMapReady: (c) {
            controller = c;
            c.setMapClickListener(widget.onMapClick);
            widget.onMapLoaded?.call(widget.mapViewState);
          },
          onCameraChanged: (_) {
            if (widget.selectedMarker != null) unawaited(_project());
          },
          onError: (e, _) {
            if (mounted) setState(() => error = e);
          },
          content: (scope) {
            scope.markerClusterGroup(
              state: widget.clusterGroupState ?? _defaultClusterGroupState,
              markers: widget.markers,
            );
          },
        ),
        if (error != null) Center(child: Text(error.toString())),
        if (selected != null &&
            selectedPostOffice is PostOffice &&
            anchor != null)
          CustomSingleChildLayout(
            delegate: _BubbleLayout(anchor!, icon: selected.icon),
            child: InfoBubble(
              bubbleColor: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black
                  : Colors.white,
              child: PostOfficeInfoView(
                info: selectedPostOffice,
                onClick: widget.onInfoWndClick,
              ),
            ),
          ),
      ],
    );
  }
}

/// android-sdk example-app の `PostOfficeInfoView`。
class PostOfficeInfoView extends StatelessWidget {
  const PostOfficeInfoView({super.key, required this.info, this.onClick});
  final PostOffice info;
  final void Function(PostOffice)? onClick;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onClick == null ? null : () => onClick!(info),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 240),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(info.name, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(info.address),
        ],
      ),
    ),
  );
}
