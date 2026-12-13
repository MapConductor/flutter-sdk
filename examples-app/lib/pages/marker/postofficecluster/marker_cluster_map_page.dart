part of '../../../main.dart';

/// android-sdk example-app の `MarkerClusterMapPage`: 郵便局 24,526 件を
/// `MarkerClusterGroup` でまとめる。
class MarkerClusterMapPage extends StatefulWidget {
  const MarkerClusterMapPage({super.key, this.local = false});
  final bool local;
  @override
  State<MarkerClusterMapPage> createState() => MarkerClusterMapPageState();
}

class MarkerClusterMapPageState extends State<MarkerClusterMapPage> {
  static const id = 'marker-postoffice-cluster';
  final model = MarkerClusterMapPageViewModel(
    postOfficeIcon: ImageIcon(asset: 'assets/postoffice.webp', scale: 0.5),
  );
  final _componentKey = GlobalKey<MarkerClusterMapComponentState>();
  MarkerClusterMapComponentState? get component => _componentKey.currentState;

  final _clusterIcons = <String, MarkerIconInterface>{};
  MarkerIconInterface clusterIconProvider(int count) {
    final label = clusterCountLabel(count);
    return _clusterIcons[label] ??= ClusterCountIcon(label);
  }

  late final MarkerClusterGroupState clusterState = MarkerClusterGroupState(
    clusterIconProvider: clusterIconProvider,
    enableZoomAnimation: true,
    enablePanAnimation: true,
    debugHullPolygons: model.debugHullPolygons.value,
    // spiderfyMinZoom: 18,
    minClusterSize: 3,
    clusterRadiusPx: 80,
    // クラスターをクリックしたら重心へズームインする（React と同じ）。
    onClusterClick: model.onClusterClicked,
  );

  @override
  void initState() {
    super.initState();
    model.onMapViewChanged(
      MapLibreViewState(
        id: id,
        initialCameraPosition: MarkerClusterMapPageViewModel.initCameraPosition,
        mapDesignType: widget.local ? localStyle() : MapLibreDesign.OsmBright,
      ),
    );
    model.debugHullPolygons.addListener(_syncDebug);
  }

  void _syncDebug() =>
      clusterState.debugHullPolygons = model.debugHullPolygons.value;

  @override
  void dispose() {
    model.debugHullPolygons.removeListener(_syncDebug);
    clusterState.dispose();
    model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DemoMapPageScaffold(
    id: id,
    child: SafeArea(
      top: false,
      left: false,
      right: false,
      child: AnimatedBuilder(
        animation: Listenable.merge([
          model.markerList,
          model.selectedMarker,
          model.isMapLoaded,
          model.isDataLoading,
          model.debugHullPolygons,
        ]),
        builder: (context, _) => Stack(
          fit: StackFit.expand,
          children: [
            MarkerClusterMapComponent(
              key: _componentKey,
              mapViewState: model.mapViewState!,
              selectedMarker: model.selectedMarker.value,
              markers: model.markerList.value,
              onMapLoaded: model.onMapLoaded,
              onMapClick: model.onMapClick,
              onInfoWndClick: model.onInfoClick,
              clusterGroupState: clusterState,
            ),
            if (!widget.local)
              const Positioned(
                bottom: 4,
                left: 6,
                right: 4,
                child: IgnorePointer(
                  child: Text(
                    '© OpenStreetMap contributors · 国土数値情報 郵便局データ',
                    style: TextStyle(
                      fontSize: 10,
                      backgroundColor: Color(0xe6ffffff),
                      color: Color(0xff152b36),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      const Text('Controls'),
                      const Spacer(),
                      Switch(
                        value: model.debugHullPolygons.value,
                        thumbIcon: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? const Icon(Icons.check)
                              : null,
                        ),
                        onChanged: (checked) =>
                            model.debugHullPolygons.value = checked,
                      ),
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('debug'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (!model.isMapLoaded.value || model.isDataLoading.value)
              Center(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Loading Post Offices',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(
                          !model.isMapLoaded.value
                              ? 'Preparing map...'
                              : 'Generating markers...',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

String clusterCountLabel(int count) {
  if (count > 1000) return '1k+';
  if (count > 200) return '200+';
  if (count > 100) return '100+';
  return count.toString();
}

/// The cluster icon of the Android sample: `cluster_red.png` with the count
/// drawn on it (`drawClusterIcon`), shown as a centred 48 dp square like its
/// `ImageIcon(anchor = Offset(0.5f, 0.5f))`.
class ClusterCountIcon implements RasterizedMarkerIcon {
  ClusterCountIcon(this.label) {
    ready = _render();
  }

  final String label;
  static const _labelTextSizePx = 170.0;
  static const _labelRect = Rect.fromLTRB(15, 20, 497, 184);
  static const _sourceSize = 512.0;
  static Future<ui.Image>? _background;

  @override
  late final Future<MarkerIconInterface> ready;
  BitmapIcon? _bitmap;

  @override
  double get scale => 1;
  @override
  Offset get anchor => const Offset(0.5, 0.5);
  @override
  Offset get infoAnchor => const Offset(0.5, 0.5);
  @override
  double get iconSize => 48;
  @override
  bool get debug => false;

  @override
  BitmapIcon toBitmapIcon() =>
      _bitmap ??
      BitmapIcon(
        bitmap: Uint8List(0),
        anchor: anchor,
        size: Size(iconSize, iconSize),
      );

  @override
  bool whenImageLoaded(void Function() listener) {
    if (_bitmap != null) return false;
    ready.then((_) => listener());
    return true;
  }

  static Future<ui.Image> _loadBackground() async {
    final data = await rootBundle.load('assets/cluster_red.png');
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    return (await codec.getNextFrame()).image;
  }

  Future<MarkerIconInterface> _render() async {
    final background = await (_background ??= _loadBackground());
    final px = (iconSize * ResourceProvider.getBitmapDensity()).round();
    final k = px / _sourceSize;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      background,
      Rect.fromLTWH(
        0,
        0,
        background.width.toDouble(),
        background.height.toDouble(),
      ),
      Rect.fromLTWH(0, 0, px.toDouble(), px.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final builder =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              textAlign: TextAlign.center,
              fontSize: _labelTextSizePx * k,
              fontWeight: FontWeight.bold,
            ),
          )
          ..pushStyle(ui.TextStyle(color: const Color(0xffffffff)))
          ..addText(label);
    final paragraph = builder.build()
      ..layout(ui.ParagraphConstraints(width: _labelRect.width * k));
    canvas.drawParagraph(
      paragraph,
      Offset(
        _labelRect.left * k,
        _labelRect.center.dy * k - paragraph.height / 2,
      ),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(px, px);
    picture.dispose();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    _bitmap = BitmapIcon(
      bitmap: png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
      anchor: anchor,
      size: Size(iconSize, iconSize),
    );
    return this;
  }
}
