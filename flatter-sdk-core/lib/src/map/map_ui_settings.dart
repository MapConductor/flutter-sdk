import 'map_capability.dart';
import 'map_diagnostics.dart';
import 'map_paddings_impl.dart';

class MapUISettings {
  const MapUISettings({
    this.scrollGesture = true,
    this.zoomGesture = true,
    this.rotateGesture = true,
    this.tiltGesture = true,
    this.paddings = MapPaddings.Zeros,
  });

  static const Default = MapUISettings();
  static const None = MapUISettings(
    scrollGesture: false,
    zoomGesture: false,
    rotateGesture: false,
    tiltGesture: false,
  );

  final bool scrollGesture;
  final bool zoomGesture;
  final bool rotateGesture;
  final bool tiltGesture;
  final MapPaddings paddings;
}

enum MapGesture {
  Scroll('scrollGesture'),
  Zoom('zoomGesture'),
  Rotate('rotateGesture'),
  Tilt('tiltGesture');

  const MapGesture(this.settingName);
  final String settingName;
}

extension MapGestureCapability on MapGesture {
  MapCapability get capability => switch (this) {
        MapGesture.Scroll => MapCapability.GestureScroll,
        MapGesture.Zoom => MapCapability.GestureZoom,
        MapGesture.Rotate => MapCapability.GestureRotate,
        MapGesture.Tilt => MapCapability.GestureTilt,
      };
}

abstract final class MapUISettingsDiagnostics {
  static void warnIfRequested({
    required bool requested,
    required MapGesture gesture,
    required String provider,
    required String reason,
  }) {
    MapDiagnostics.reportIfRequested(
      requested: !requested,
      capability: gesture.capability,
      level: MapDiagnosticLevel.Ignored,
      provider: provider,
      reason: reason,
      subject: gesture.settingName,
    );
  }

  static void resetWarnings() => MapDiagnostics.resetWarnings();
}
