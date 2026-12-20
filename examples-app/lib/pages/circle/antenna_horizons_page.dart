part of '../../main.dart';

/// US cell positions as 500 m circles: android's `AntennaHorizonsPage`.
/// The circles are one `scope.circles(...)` in the map's `content`; the SDK
/// draws them in tiles, and its onAddStart / onAddProgress / onAddEnd show
/// the drawing overlay while they go on the map.
extension AntennaHorizonsPage on DemoState {
  Future<void> loadAntennas() async {
    final data = await rootBundle.load('assets/antennas/us-antennas.bin');
    final rows = await compute(AntennaTable.new, data);
    if (!mounted) return;
    void clicked(CircleEvent event) {
      final index = int.tryParse(
        (event.state.extra as String).substring('asr-'.length),
      );
      antennaTap = index == null ? null : rows[index];
      refresh();
    }

    final fills = [
      for (final c in carrierColors) Color(c).withValues(alpha: .65),
    ];
    final strokes = [
      for (final c in carrierColors) Color(c).withValues(alpha: .35),
    ];
    antennaRows = rows;
    antennaCircles = [
      for (int i = 0; i < rows.length; i++)
        _antennaCircle(rows, i, fills, strokes, clicked),
    ];
    filterAntennas();
  }

  static CircleState _antennaCircle(
    AntennaTable rows,
    int i,
    List<Color> fills,
    List<Color> strokes,
    OnCircleEventHandler clicked,
  ) {
    final p = 8 + 16 * i;
    final carrier = rows.carrierAt(i);
    final id = 'asr-$i';
    return CircleState(
      center: GeoPoint.fromLatLong(
        rows.data.getInt32(p, Endian.little) / 1e5,
        rows.data.getInt32(p + 4, Endian.little) / 1e5,
      ),
      radiusMeters: 500,
      id: id,
      geodesic: true,
      zIndex: i,
      strokeWidth: .5,
      strokeColor: strokes[carrier],
      fillColor: fills[carrier],
      extra: id,
      onClick: clicked,
    );
  }

  /// The circles of the carriers turned on.
  void filterAntennas() {
    final rows = antennaRows;
    if (rows == null) return;
    antennaTap = null;
    antennaShown = carrierMask == 15
        ? antennaCircles
        : carrierMask == 0
        ? const []
        : [
            for (int i = 0; i < rows.length; i++)
              if (carrierMask & (1 << rows.carrierAt(i)) != 0)
                antennaCircles[i],
          ];
    count = antennaShown.length;
    message('$count / ${rows.length} circles');
  }

  void antennaContent(MapViewScope scope) {
    scope.circles(
      antennaShown,
      onAddStart: (total) {
        antennaAdding = (0, total);
        refresh();
      },
      onAddProgress: (added, total) {
        antennaAdding = (added, total);
        refresh();
      },
      onAddEnd: (_) {
        antennaAdding = null;
        antennaAddEnds++;
        refresh();
      },
    );
    final tap = antennaTap;
    if (tap != null) {
      scope.infoBubble(
        position: GeoPoint.fromLatLong(tap.lat, tap.lon),
        child: Text(
          '${carrierNames[tap.carrier]}\n'
          'Cell position · Display radius: 500 m',
        ),
      );
    }
  }

  /// Over the map between onAddStart and onAddEnd.
  Widget antennaOverlay() {
    final adding = antennaAdding;
    if (adding == null) return const SizedBox.shrink();
    final (added, total) = adding;
    return _DrawingOverlay(
      text: total == 0
          ? 'Drawing the map…'
          : 'Adding to the map… $added / $total',
    );
  }
}

/// Shown after 150 ms, as android's and the web sample's overlay are, so
/// that a short redraw does not flash; it does not take touches, so the map
/// can still be moved while it draws.
class _DrawingOverlay extends StatefulWidget {
  const _DrawingOverlay({required this.text});
  final String text;
  @override
  State<_DrawingOverlay> createState() => _DrawingOverlayState();
}

class _DrawingOverlayState extends State<_DrawingOverlay> {
  bool visible = false;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    timer = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => visible = true);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return IgnorePointer(
      child: ColoredBox(
        color: const Color(0x330f172a),
        child: Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                  const SizedBox(height: 10),
                  Text(widget.text, key: const ValueKey('drawing')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
