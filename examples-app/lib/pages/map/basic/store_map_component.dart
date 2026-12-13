part of '../../../main.dart';

class StoreMapComponent extends StatefulWidget {
  const StoreMapComponent({
    super.key,
    required this.model,
    required this.onDirectionButtonClick,
  });
  final StoreMapPageViewModel model;
  final void Function(MarkerState) onDirectionButtonClick;
  @override
  State<StoreMapComponent> createState() => StoreMapComponentState();
}

class StoreMapComponentState extends State<StoreMapComponent> {
  MapLibreViewController? controller;
  bool ready = false;
  Object? error;
  Offset? anchor;
  int revision = 0;
  StoreMapPageViewModel get model => widget.model;
  @override
  void initState() {
    super.initState();
    model.selectedMarker.addListener(project);
  }

  @override
  void dispose() {
    model.selectedMarker.removeListener(project);
    super.dispose();
  }

  void failed(Object e, StackTrace trace) {
    if (mounted) setState(() => error = e);
  }

  Future<void> project() async {
    final marker = model.selectedMarker.value;
    final token = ++revision;
    if (marker == null) {
      if (mounted) setState(() => anchor = null);
      return;
    }
    final p = await controller!.holder.toScreenOffsetAsync(marker.position);
    if (mounted && token == revision) setState(() => anchor = p);
  }

  Future<void> start(MapLibreViewController c) async {
    controller = c;
    final list = await starbucksHIList();
    final icons = <String, AbstractDefaultIcon>{};
    for (final name in list.map((e) => (e.extra as StoreInfo).store).toSet()) {
      icons[name] = DrawableDefaultIcon(asset: 'assets/$name.webp');
    }
    if (!mounted) return;
    model.markerList = [
      for (final m in list)
        m.copy(
          icon: icons[(m.extra as StoreInfo).store],
          draggable: true,
          onClick: model.onMarkerClick,
          onDrag: (MarkerState m) => project(),
          onDragEnd: (MarkerState m) => project(),
        ),
    ];
    c.setMapClickListener(model.onMapClick);
    await c.compositionMarkers(model.markerList);
    if (mounted) setState(() => ready = true);
  }

  @override
  Widget build(BuildContext context) {
    final selected = model.selectedMarker.value;
    return Stack(
      fit: StackFit.expand,
      children: [
        MapLibreMapView(
          state: model.mapViewState!,
          onMapReady: start,
          onCameraChanged: (_) {
            if (model.selectedMarker.value != null) project();
          },
          onError: failed,
        ),
        if (error != null) Center(child: Text(error.toString())),
        if (selected != null && anchor != null)
          CustomSingleChildLayout(
            delegate: _BubbleLayout(anchor!, icon: selected.icon),
            child: InfoBubble(
              bubbleColor: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black
                  : Colors.white,
              child: StoreInfoView(
                info: selected.extra as StoreInfo,
                onClick: () => widget.onDirectionButtonClick(selected),
              ),
            ),
          ),
      ],
    );
  }
}

class _BubbleLayout extends SingleChildLayoutDelegate {
  _BubbleLayout(
    Offset position, {
    MarkerIconInterface? icon,
    double height = 48,
  }) : anchor = _attach(position, icon, height);
  static Offset _attach(
    Offset position,
    MarkerIconInterface? icon,
    double height,
  ) {
    if (icon == null) return Offset(position.dx, position.dy - height);
    final bitmap = icon.toBitmapIcon();
    return Offset(position.dx + (icon.infoAnchor.dx - bitmap.anchor.dx) * bitmap.size.width, position.dy +
          (icon.infoAnchor.dy - bitmap.anchor.dy) * bitmap.size.height);
  }

  final Offset anchor;
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();
  @override
  ui.Offset getPositionForChild(Size size, Size childSize) =>
      ui.Offset(anchor.dx - childSize.width / 2, anchor.dy - childSize.height);
  @override
  bool shouldRelayout(_BubbleLayout old) => old.anchor != anchor;
}
