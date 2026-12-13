import 'dart:async';

import 'attribution_rule.dart';
import 'map_design_type_interface.dart';
import 'map_service_registry.dart';
import 'map_view_state.dart';

abstract class VectorStyleSupport {
  String? get currentStyleUrl => null;
  void showStyle(String styleUrl,
      {List<AttributionRule> attributionRules = const []});
  void clearStyle();
}

final VectorStyleSupportKey = MapServiceKey<VectorStyleSupport>();

class VectorStyleAsDesign<Design extends MapDesignTypeInterface<Object?>>
    extends VectorStyleSupport {
  VectorStyleAsDesign(this.state, {this.urlOf, required this.designFor});

  final MapViewStateInterface<Design> state;
  final String? Function(Design)? urlOf;
  final Design Function(String, List<AttributionRule>) designFor;
  Design? _installed;
  String? _installedUrl;
  Design? _previous;
  Timer? _pendingClear;

  @override
  void showStyle(String styleUrl,
      {List<AttributionRule> attributionRules = const []}) {
    _pendingClear?.cancel();
    _pendingClear = null;
    final current = _installed;
    if (current != null &&
        _installedUrl == styleUrl &&
        state.mapDesignType.id == current.id) return;
    final design = designFor(styleUrl, attributionRules);
    if (current == null) _previous = state.mapDesignType;
    _installed = design;
    _installedUrl = styleUrl;
    state.mapDesignType = design;
  }

  @override
  void clearStyle() {
    if (_installed == null) return;
    _pendingClear?.cancel();
    _pendingClear = Timer(const Duration(milliseconds: 100), () {
      _pendingClear = null;
      final current = _installed;
      final restore = _previous;
      _installed = null;
      _installedUrl = null;
      _previous = null;
      if (current != null &&
          restore != null &&
          state.mapDesignType.id == current.id) {
        state.mapDesignType = restore;
      }
    });
  }

  @override
  String? get currentStyleUrl {
    final design = _installed == null ? state.mapDesignType : _previous;
    return design == null ? null : urlOf?.call(design);
  }
}
