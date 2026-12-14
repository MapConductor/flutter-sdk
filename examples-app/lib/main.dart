import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'sections.dart';

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flatter_for_googlemaps/flatter_for_googlemaps.dart'
    show
        GoogleMapDesign,
        GoogleMapView,
        GoogleMapViewController,
        GoogleMapViewState;
import 'package:flatter_marker_clustering/flatter_marker_clustering.dart';
import 'package:flutter/services.dart' show rootBundle, PlatformException;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:material_ui/material_ui.dart' hide Offset, ImageIcon;

import 'catalog.dart';
import 'biodiversity.dart';
import 'antenna.dart';

import 'package:flutter/foundation.dart' show compute;

import 'data.dart';
import 'offline.dart';
import 'archive.dart';
import 'platform/platform.dart';

part 'layers.dart';
part 'map_view_container.dart';
part 'pages/pmtiles_page.dart';
part 'pages/ground_image_page.dart';
part 'pages/offline_map_page.dart';
part 'pages/vector_pages.dart';
part 'pages/map/camera_sync_page.dart';
part 'pages/marker_pages.dart';
part 'pages/marker/labelposition/marker_label_position_page.dart';
part 'pages/marker/icons/marker_basic_map_component.dart';
part 'pages/marker/animation/animation_map_component.dart';
part 'pages/geometry_pages.dart';
part 'pages/map/camera_pages.dart';
part 'demo_map_page_scaffold.dart';
part 'pages/map/basic/demo_data.dart';
part 'pages/map/basic/store_info_view.dart';
part 'pages/map/basic/store_map_component.dart';
part 'pages/map/basic/store_map_page_view_model.dart';
part 'pages/map/basic/store_map_page.dart';
part 'pages/marker/postofficecluster/marker_cluster_map_component.dart';
part 'pages/marker/postofficecluster/marker_cluster_map_page.dart';
part 'pages/marker/postofficecluster/marker_cluster_map_page_view_model.dart';

Future<void> main() async {
  // Flutter web loads the Maps JavaScript API itself, with the key from
  // `--dart-define=GOOGLE_MAPS_API_KEY=...` (Android and iOS read theirs from
  // secrets.properties / Secrets.xcconfig).
  const googleMapsApiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');
  if (googleMapsApiKey.isNotEmpty) await loadGoogleMapsScript(googleMapsApiKey);
  runApp(const Examples());
}

class Examples extends StatelessWidget {
  const Examples({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'MapConductor',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xff006b67),
      useMaterial3: true,
    ),
    home: const StoreMapPage(),
    routes: {
      for (final id in catalog.keys)
        '/$id': (_) => switch (id) {
          'map-basic' => const StoreMapPage(),
          'marker-postoffice-cluster' => const MarkerClusterMapPage(),
          _ => Demo(id),
        },
    },
  );
}

const tokyo = GeoPoint.fromLatLong(35.6812, 139.7671);
const second = GeoPoint.fromLatLong(35.685, 139.756);
const sw = GeoPoint.fromLatLong(35.674, 139.755),
    ne = GeoPoint.fromLatLong(35.688, 139.779);
final area = GeoRectBounds(southWest: sw, northEast: ne);
MapCameraPosition initial(String id) {
  final (lat, lon, z) = switch (id) {
    'vector-tile' || 'vector-style' => (35.68049, 139.76669, 12.0),
    'offline-map' => (35.6805, 139.7675, 13.0),
    'tilt-map' => (48.858140690309604, 2.2945027576710344, 17.0),
    'map-flyTo' => (35.6762, 139.6503, 0.0),
    'map-fitBounds' => (35.68, 139.76, 10.0),
    'map-design' => (21.382314, -157.933097, 12.0),
    'map-visibleregion' => (21.3069, -157.8583, 10.0),
    'map-projected' => (35.681236, 139.767125, 12.0),
    'ui-settings' || 'camera-restriction' => (35.681236, 139.767125, 14.0),
    'map-camerasync' => (35.6812, 139.7671, 12.0),
    'boston-roads' => (42.3555, -71.0605, 14.0),
    'boston-buildings' => (42.35545, -71.0605, 16.0),
    'antenna-horizons' => (39.0, -98.0, 4.0),
    'groundImage' => (-26.479235, 31.306239, 15.0),
    'marker-animation' => (21.382314, -157.933097, 9.0),
    'marker-basic' => (.014, .008, 15.0),
    'simple-info-bubble' ||
    'rich-content-info-bubble' => (37.7749, -122.4194, 10.0),
    'multiple-info-bubbles' => (37.7749, -122.4194, 15.0),
    'styled-info-bubble' => (35.6812, 139.7671, 14.0),
    'marker-label-position' => (
      MarkerLabelPositionPage.center.latitude,
      MarkerLabelPositionPage.center.longitude,
      14.0,
    ),
    'geojson-basic' => (25.255377, 55.3089185, 13.0),
    'pmtiles' => (43.7696, 11.2558, 14.0),
    'marker-postoffice' || 'heatmap-overlay' => (35.68049, 139.76669, 10.0),
    'gbif-japan' => (36.5, 137.5, 5.0),
    'polygon-geodesic' => (30.0, 0.0, 1.0),
    'circle' => (21.382314, -157.933097, 3.0),
    'polyline' => (21.382314, -157.933097, 15.0),
    'polyline-click' => (35.548852, 139.784086, 4.0),
    'polygon' => (41.796855, 140.756910, 16.0),
    'polygon-click' => (36.73030, -120.24512, 5.0),
    'polygon-hole' => (43.0602, 141.3195, 11.0),
    'polygons' => (35.6835, 139.7097, 14.0),
    'geojson-layer' => (35.68, 139.77, 13.0),
    'kml-layer' => (35.685, 139.76, 13.0),
    'raster-header' => (35.681236, 139.767125, 8.0),
    'raster-layer' => (35.6812, 139.7671, 7.0),
    'marker-streettree' => (35.6812, 139.7671, 11.0),
    _ => (tokyo.latitude, tokyo.longitude, 14.0),
  };
  return MapCameraPosition(
    position: GeoPoint.fromLatLong(lat, lon),
    zoom: z,
    tilt: id == 'ui-settings' ? 30 : 0,
    bearing: id == 'tilt-map'
        ? 270
        : id == 'ui-settings'
        ? 20
        : 0,
  );
}

MapLibreDesign localStyle([bool dark = false]) => MapLibreDesign(
  id: 'local-$dark',
  styleJsonURL: jsonEncode({
    'version': 8,
    'sources': {},
    'layers': [
      {
        'id': 'base',
        'type': 'background',
        'paint': {'background-color': dark ? '#174651' : '#e4efef'},
      },
    ],
  }),
);

class Demo extends StatefulWidget {
  const Demo(this.id, {super.key, this.local = false});
  final String id;
  final bool local;
  @override
  DemoState createState() => DemoState();
}

class DemoState extends State<Demo> {
  String get id => widget.id;
  final vectorOptions = VectorOptions();
  bool styleAvailable = false;
  @override
  void initState() {
    super.initState();
    if (id == 'offline-map') unawaited(setupOffline().catchError(fail));
    if (vectorPage)
      unawaited(
        loadVector()
            .then((_) {
              styleAvailable = true;
              refresh();
            })
            .catchError(fail),
      );
  }

  late final MapViewState<Object?> state = providerViewState(
    id: id,
    camera: initial(id),
    maplibreDesign: widget.local || id == 'pmtiles' || id == 'offline-map'
        ? localStyle()
        : MapLibreDesign.OsmBright,
  );

  /// Camera Sync's second pane: MapLibre beside Google Maps (and beside
  /// MapLibre), so that the page syncs two engines when Google is selected.
  late final MapViewState<Object?> mirror = providerViewState(
    id: 'mirror',
    camera: initial(id),
    maplibreDesign: widget.local ? localStyle(true) : MapLibreDesign.OsmBright,
    provider: 'maplibre',
  );
  BaseMapViewController? controller, other;
  BaseMapViewController get c => controller!;

  /// The MapLibre map; only MapLibre pages with native style layers use it.
  ml.MapLibreMapController get map => (c as MapLibreViewController).map;
  bool get google => state is GoogleMapViewState;
  bool ready = false, busy = false, alternate = false, offline = false;
  String? error;
  String status = 'Loading…';
  GeoPoint? tappedPoint;
  int projectionSequence = 0;
  int bostonArea = 0;
  int count = 0, variant = 0;
  final layerIds = <String>[];
  HeaderEcho? probe;
  ArchiveServer? archives;
  AntennaTiles? antennas;
  int carrierMask = 15;
  double rasterOpacity = .75;
  Timer? rasterTimer;
  Map details = {};
  GeoPoint? inspected;
  Offset? infoPosition;
  final biodiversity = Biodiversity();
  final geometry = GeometryModel();
  final campus = CampusModel();
  late final package = AreaPackage(fixture: widget.local);
  LocalTileServer? localServer;
  String offlineRoot = "";
  bool selecting = false;
  Timer? timer, clearBounds;
  double tilt = 0;
  List<Offset> anchors = [];
  final pinsModel = PinModel();
  bool get bubble =>
      id.contains('bubble') ||
      const {
        'marker-label-position',
        'marker-animation',
        'marker-basic',
      }.contains(id);
  bool? rightActive = false;
  bool get sync => id == 'map-camerasync';
  bool get bulk => const {
    'marker-postoffice',
    'marker-streettree',
    'boston-buildings',
    'boston-roads',
    'geojson-basic',
    'geojson-layer',
    'heatmap-overlay',
    'gbif-japan',
    'kml-layer',
  }.contains(id);
  void refresh() {
    if (mounted) setState(() {});
  }

  void message(String text) {
    status = text;
    refresh();
  }

  void fail(Object e, StackTrace s) {
    if (!mounted) return;
    debugPrint('$id: $e\n$s');
    error = e.toString();
    refresh();
  }

  Future<void> run(Future<void> Function() fn) async {
    if (busy || !mounted) return;
    busy = true;
    error = null;
    refresh();
    try {
      await fn();
    } catch (e, s) {
      fail(e, s);
    } finally {
      busy = false;
      refresh();
    }
  }

  Future<void> start(BaseMapViewController value) async {
    controller = value;
    value.setMapClickListener((p) {
      if (inspectionPage) {
        details = {};
        inspected = null;
        infoPosition = null;
        refresh();
        return;
      }
      if (antennas != null) {
        final index = antennas!.index;
        final hit = index.pick(p, carrierMask);
        if (hit != null) {
          message('${carrierNames[index.carrier[hit]]} · #$hit · 500 m');
          return;
        }
      }
      if (id == 'map-projected') {
        unawaited(dropProjection(p).catchError(fail));
        return;
      }
      message(
        'Map · ${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}',
      );
    });
    await run(() async {
      status = catalog[id]!;
      if (sync) {
        await syncShapes(c);
      } else if (id == 'map-fitBounds') {
        await fitMarker();
      } else if (id == 'map-flyTo') {
        await flyToPins();
      } else if (id == 'tilt-map') {
        await tiltPins();
      } else if (id == 'antenna-horizons') {
        final data = await rootBundle.load('assets/antennas/us-antennas.bin');
        final index = await compute(AntennaIndex.new, data);
        if (!mounted) return;
        await antennaLayer(index);
      } else if (bulk) {
        await drawData();
      } else if (id == 'groundImage') {
        await campusPage();
      } else if (id == 'raster-layer' || id == 'raster-header') {
        await raster();
      } else if (id == 'vector-style' || id == 'vector-tile') {
        if (google) {
          message(mapLibreStyleOnly);
        } else {
          layerIds.addAll((await map.getLayerIds()).whereType<String>());
          message('${layerIds.length} layers');
        }
      } else if (id == 'pmtiles') {
        await pmtiles();
      } else if (id == 'camera-restriction') {
        await restrictionPage();
      } else if (bubble) {
        await pins();
      } else if (id != 'offline-map') {
        await shapes();
      }
      await readCamera();
      ready = true;
    });
  }

  Future<void> readCamera() async {
    if (!mounted || controller == null) return;
    if (bubble) {
      anchors = await Future.wait(
        pinsModel.items.map((m) => c.screenOffset(m.position)),
      );
      refresh();
    }
    if (id == 'map-visibleregion') {
      final b = (await c.visibleRegionAsync()).bounds;
      String pos(GeoPointInterface p) =>
          '${p.latitude.toStringAsFixed(4)}, ${p.longitude.toStringAsFixed(4)}';
      message('SW ${pos(b.southWest!)}  NE ${pos(b.northEast!)}');
    }
    if (id == 'map-projected') {
      final center = state.cameraPosition.position;
      final p = WebMercator.project(center);
      message('EPSG:3857   X ${p.x.round()}   Y ${p.y.round()} m');
    }
  }

  void changed(MapCameraPosition camera) {
    if (!ready) return;
    if (inspected != null)
      unawaited(
        c.screenOffset(inspected!).then((value) {
          if (inspected != null) {
            infoPosition = value;
            refresh();
          }
        }),
      );
    if (geometry.click != null) unawaited(projectClick());
    if (sync) syncChanged(false, camera);
    if (id == 'tilt-map' || id == 'camera-restriction')
      message(
        '${camera.position.latitude.toStringAsFixed(4)}, ${camera.position.longitude.toStringAsFixed(4)} · z${camera.zoom.toStringAsFixed(1)} · ${camera.tilt.round()}°',
      );
    timer?.cancel();
    timer = Timer(Duration(milliseconds: id == "gbif-japan" ? 250 : 80), () {
      if (!mounted) return;
      if (id == 'marker-streettree' || id == 'geojson-layer') {
        unawaited(run(() => drawData(reload: true)));
      }
      if (id == 'gbif-japan' && cloudEndpoint.isNotEmpty) {
        unawaited(run(() => drawData(reload: true)));
      }
      unawaited(readCamera().catchError(fail));
    });
  }

  Future<void> action() => run(() async {
    alternate = !alternate;
    variant++;
    if (id == 'antenna-horizons') {
      await c.moveCameraNow(
        alternate
            ? MapCameraPosition(
                position: const GeoPoint.fromLatLong(64, -150),
                zoom: 5,
              )
            : initial(id),
      );
    } else if (id == 'raster-header') {
      await c.unmountRasterLayer('tiles');
      await probe?.close();
      await raster();
    }
  });
  @override
  void dispose() {
    timer?.cancel();
    clearBounds?.cancel();
    campus.debounce?.cancel();
    rasterTimer?.cancel();
    probe?.close();
    if (id == 'offline-map') package.dispose();
    localServer?.stop();
    archives?.dispose();
    super.dispose();
  }

  String get label =>
      id == 'antenna-horizons' ? (alternate ? 'USA' : 'Alaska') : 'Send again';
  @override
  Widget build(BuildContext context) {
    if ((vectorPage || id == 'offline-map') && !styleAvailable)
      return DemoMapPageScaffold(
        id: id,
        child: Center(
          child: error == null
              ? const CircularProgressIndicator()
              : Text('style failed: $error'),
        ),
      );
    final primary = MapViewContainer(
      state: state,
      onMapReady: start,
      onError: fail,
      onCameraChanged: changed,
    );
    return DemoMapPageScaffold(
      id: id,
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (sync) syncPage(primary) else primary,
                  if (geometry.anchor != null && id != 'polyline-click')
                    CustomSingleChildLayout(
                      delegate: _BubbleLayout(geometry.anchor!),
                      child: InfoBubble(child: Text(status)),
                    ),
                  if (bubble) ...pinOverlays(),
                  if (infoPosition != null && details.isNotEmpty)
                    CustomSingleChildLayout(
                      delegate: _BubbleLayout(
                        infoPosition!,
                        height: id == 'marker-streettree' ? 5 : 24,
                      ),
                      child: InfoBubble(
                        child: InkWell(
                          onTap: () {
                            if (id.startsWith('marker-postoffice') &&
                                inspected != null)
                              state.moveCameraTo(
                                MapCameraPosition(
                                  position: inspected!,
                                  zoom: 18,
                                  tilt: 30,
                                ),
                                durationMillis: 2000,
                              );
                          },
                          child: Text(
                            [
                              details['name'],
                              details['address'],
                            ].whereType<String>().join('\n'),
                          ),
                        ),
                      ),
                    ),

                  if (!widget.local)
                    Positioned(
                      bottom: 4,
                      left: 6,
                      right: 4,
                      child: IgnorePointer(
                        child: Text(
                          credit,
                          style: const TextStyle(
                            fontSize: 10,
                            backgroundColor: Color(0xe6ffffff),
                            color: Color(0xff152b36),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (busy) const LinearProgressIndicator(),
            if (sync)
              const SizedBox.shrink()
            else if (id == 'ui-settings')
              gesturesPanel()
            else if (id.startsWith('boston-'))
              bostonPanel()
            else if (inspectionPage)
              inspectionPanel()
            else if (id == 'raster-layer')
              rasterPanel()
            else if (id == 'groundImage')
              campusPanel()
            else if (id == 'pmtiles')
              archivePanel()
            else if (id == 'offline-map')
              offlinePanel()
            else if (vectorPage)
              vectorPanel()
            else if (id == 'gbif-japan')
              cloudPanel()
            else if (bubble)
              pinPanel()
            else if (geometryPages.contains(id))
              shapePanel()
            else if (cameraPages.contains(id))
              cameraPanel()
            else
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        error ?? status,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: error == null ? null : Colors.red,
                        ),
                      ),
                    ),
                    if (id == 'antenna-horizons')
                      PopupMenuButton<int>(
                        enabled: ready && !busy,
                        icon: const Icon(Icons.filter_list),
                        onSelected: (i) => run(() async {
                          carrierMask ^= 1 << i;
                          await antennaLayer(antennas!.index);
                        }),
                        itemBuilder: (_) => [
                          for (int i = 0; i < 4; i++)
                            CheckedPopupMenuItem(
                              key: ValueKey('carrier-$i'),
                              value: i,
                              checked: carrierMask & (1 << i) != 0,
                              child: Text(
                                carrierNames[i],
                                style: TextStyle(
                                  color: Color(carrierColors[i]),
                                ),
                              ),
                            ),
                        ],
                      ),
                    FilledButton(
                      key: const ValueKey('action'),
                      onPressed: ready && !busy ? action : null,
                      child: Text(label),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
