import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'marker_cluster.dart';
import 'marker_cluster_strategy.dart';

/// 開いている spiderfy の扇の脚を、地図のポリラインとして描く。
///
/// ストラテジ（[SpiderfyController]）は脚の線分を流すだけで、地図には触らない。
/// それをここで地図のポリラインへ写す。android-sdk の `SpiderfyLegEffects`
/// （親の `LocalPolylineCollector` へ足す composable）の Flutter 版で、
/// 脚が変わったら content を走らせ直し、[emit] で親のスコープへ足す。
class SpiderfyLegEffects {
  SpiderfyLegEffects({
    required MarkerClusterStrategy<Object?> strategy,
    required Future<void> Function() invalidate,
  }) {
    _subscription = strategy.spiderfyLegsFlow.stream.listen((legs) {
      if (identical(legs, _legs)) return;
      _legs = legs;
      unawaited(invalidate());
    });
  }

  late final StreamSubscription<List<SpiderfyLeg>> _subscription;
  List<SpiderfyLeg> _legs = const [];

  Color legColor = const Color(0xFF666666);
  double legWidth = 1.5;

  void emit(MapViewScope scope) {
    for (final leg in _legs) {
      scope.polyline(
        PolylineState(
          points: [leg.start, leg.end],
          id: leg.id,
          strokeColor: legColor,
          strokeWidth: legWidth,
          geodesic: false,
        ),
      );
    }
  }

  void dispose() {
    unawaited(_subscription.cancel());
    _legs = const [];
  }
}
