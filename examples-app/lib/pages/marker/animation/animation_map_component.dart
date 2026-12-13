part of '../../../main.dart';

extension AnimationMapComponent on DemoState {
  void animationMapComponent() {
    _addPin(
      const GeoPoint.fromLatLong(21.3069, -157.8583),
      MarkerAnimation.Bounce,
      key: 's1',
    );
    _addPin(
      const GeoPoint.fromLatLong(21.4513, -158.0152),
      MarkerAnimation.Drop,
      key: 's2',
    );
  }
}
