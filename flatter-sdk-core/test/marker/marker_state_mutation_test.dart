import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class DeferredIcon implements ImageLoadingMarkerIcon {
  final _listeners = <void Function()>[];

  @override
  final anchor = const Offset(0.5, 1);
  @override
  final infoAnchor = const Offset(0.5, 0);
  @override
  final scale = 1.0;
  @override
  final iconSize = 24.0;
  @override
  final debug = false;

  @override
  BitmapIcon toBitmapIcon() => BitmapIcon(
        bitmap: transparentTilePng,
        anchor: anchor,
        size: const Size(1, 1),
      );

  @override
  bool whenImageLoaded(void Function() listener) {
    _listeners.add(listener);
    return true;
  }

  void finishLoading() {
    final callbacks = _listeners.toList();
    _listeners.clear();
    for (final callback in callbacks) {
      callback();
    }
  }
}

void main() {
  test('only the current loaded icon changes the marker revision', () {
    final first = DeferredIcon();
    final second = DeferredIcon();
    final marker = MarkerState(
      position: const GeoPoint.fromLatLong(35, 139),
      icon: first,
    );
    var mutations = 0;
    marker.mutations.listen(() {
      mutations++;
    });
    marker.icon = second;
    expect(mutations, 1);
    marker.icon = second;
    first.finishLoading();
    expect(marker.iconRevisionValue, 0);
    expect(mutations, 1);
    second.finishLoading();
    expect(marker.iconRevisionValue, 1);
    expect(mutations, 2);
    expect(second.toBitmapIcon().toByteArray(), isA<Uint8List>());
  });
}
