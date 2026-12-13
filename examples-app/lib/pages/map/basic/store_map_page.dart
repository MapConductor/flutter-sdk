part of '../../../main.dart';

class StoreMapPage extends StatefulWidget {
  const StoreMapPage({super.key, this.local = false});
  final bool local;
  @override
  State<StoreMapPage> createState() => _StoreMapPageState();
}

class _StoreMapPageState extends State<StoreMapPage> {
  final model = StoreMapPageViewModel();
  @override
  void initState() {
    super.initState();
    model.onMapViewChanged(
      MapLibreViewState(
        id: 'map-basic',
        initialCameraPosition: StoreMapPageViewModel.initCameraPosition,
        mapDesignType: widget.local ? localStyle() : MapLibreDesign.OsmBright,
      ),
    );
  }

  @override
  void dispose() {
    model.dispose();
    super.dispose();
  }

  Future<void> directions(MarkerState m) async {
    try {
      await const MethodChannel('com.mapconductor.examples/directions')
          .invokeMethod<void>('open', model.onDirectionButtonClick(m));
    } on PlatformException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message ?? e.code)));
    }
  }

  @override
  Widget build(BuildContext context) => DemoMapPageScaffold(
    id: 'map-basic',
    child: StoreMapComponent(model: model, onDirectionButtonClick: directions),
  );
}
