import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:material_ui/material_ui.dart';

void main() =>
    runApp(const MaterialApp(restorationScopeId: 'demo', home: DemoMap()));

class DemoMap extends StatefulWidget {
  const DemoMap({super.key});
  @override
  State<DemoMap> createState() => _DemoMapState();
}

class _DemoMapState extends State<DemoMap> {
  static const tokyo = GeoPoint.fromLatLong(35.681236, 139.767125);
  static const _offline = bool.fromEnvironment('MAPCONDUCTOR_OFFLINE_DEMO');
  final mapState = MapLibreViewState(
    mapDesignType: _offline
        ? MapLibreDesign(
            id: 'offline',
            styleJsonURL: '{"version":8,"sources":{},"layers":[{"id":"base","type":"background","paint":{"background-color":"#edf2f6"}}]}',
          )
        : null,
    initialCameraPosition: MapCameraPosition(position: tokyo, zoom: 13),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('MapConductor · MapLibre')),
    body: MapLibreMapView(
      state: mapState,
      restorationId: 'tokyo',
      onMapReady: (controller) async {
        await controller.compositionMarkers([
          MarkerState(
            id: 'tokyo-station',
            position: tokyo,
            draggable: true,
            onClick: (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Tokyo Station')));
              }
            },
          ),
        ]);
        await controller.compositionCircles([
          CircleState(
            id: 'station-area',
            center: tokyo,
            radiusMeters: 380,
            fillColor: Color(0x334277ca),
            strokeColor: Color(0xff4277ca),
            strokeWidth: 2,
          ),
        ]);
      },
    ),
  );
}
