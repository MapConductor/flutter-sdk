import '../controller/base_map_view_controller.dart';
import 'map_view_state.dart';
import 'map_view_style.dart';
import 'map_view_style_host.dart';

/// One instance per mounted view. Apply only after the widget tree commits.
class MapViewStyleEffect {
  MapViewStateInterface<Object?>? _state;
  BaseMapViewController? _controller;
  MapViewStyleHost? _host;
  void apply(
      {required MapViewStateInterface<Object?> state,
      required BaseMapViewController? controller,
      required MapViewStyle? style,
      void Function(List<String>)? onDiagnostics}) {
    if (!identical(_state, state) || !identical(_controller, controller)) {
      dispose();
      _state = state;
      _controller = controller;
      if (controller != null)
        _host = MapViewStyleHost(state.serviceRegistry, controller);
    }
    _host?.apply(style, onDiagnostics: onDiagnostics);
  }

  void dispose() {
    _host?.dispose();
    _host = null;
    _state = null;
    _controller = null;
  }
}
