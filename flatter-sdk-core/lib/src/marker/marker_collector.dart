import '../overlay_collector.dart';
import 'marker.dart';

class MarkerCollector extends OverlayCollector<MarkerState> {
  MarkerCollector({super.updateDebounce = const Duration(milliseconds: 5)});
}
