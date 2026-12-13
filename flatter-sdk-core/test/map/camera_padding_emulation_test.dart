import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Native camera consumes padding and applies Kotlin tilt clamping', () {
    const target = GeoPoint(latitude: 35, longitude: 139);
    const paddings = MapPaddings(top: 200);
    final camera = MapCameraPosition(
      position: target,
      zoom: 12,
      tilt: -45,
      paddings: paddings,
      fov: 37,
    );
    final native = CameraPaddingEmulation.toNativeCamera(camera,
        fov: 37, viewportHeight: 600);
    expect(native.paddings, same(MapPaddings.Zeros));
    final flat = CameraPaddingEmulation.toNativeCamera(
      camera.copy(tilt: 0),
      fov: 37,
      viewportHeight: 600,
    );
    expect(native.position, flat.position);
    final restored = CameraPaddingEmulation.fromNativeCamera(
      native,
      paddings: paddings,
      fov: null,
      viewportHeight: 600,
    );
    expect(restored.fov, 37);
    expect(restored.position.latitude, closeTo(target.latitude, 1e-7));
  });
}
