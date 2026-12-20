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
  BaseMapViewController? controller;
  bool ready = false;
  Object? error;
  StoreMapPageViewModel get model => widget.model;
  @override
  void initState() {
    super.initState();
    model.selectedMarker.addListener(refresh);
  }

  @override
  void dispose() {
    model.selectedMarker.removeListener(refresh);
    super.dispose();
  }

  /// The selection changed or a marker was dragged: `content` runs again and
  /// the bubble follows (the markers are the controller's, so the SDK does
  /// not hear them move).
  void refresh() {
    if (mounted) setState(() {});
  }

  void failed(Object e, StackTrace trace) {
    if (mounted) setState(() => error = e);
  }

  Future<void> start(BaseMapViewController c) async {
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
          onDrag: (MarkerState m) => refresh(),
          onDragEnd: (MarkerState m) => refresh(),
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
        MapViewContainer(
          state: model.mapViewState!,
          onMapReady: start,
          onError: failed,
          content: (scope) {
            if (selected == null) return;
            scope.infoBubble(
              marker: selected,
              bubbleColor: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black
                  : Colors.white,
              child: StoreInfoView(
                info: selected.extra as StoreInfo,
                onClick: () => widget.onDirectionButtonClick(selected),
              ),
            );
          },
        ),
        if (error != null) Center(child: Text(error.toString())),
      ],
    );
  }
}
