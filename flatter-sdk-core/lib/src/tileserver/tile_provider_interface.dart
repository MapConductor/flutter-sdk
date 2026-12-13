import 'dart:async';
import 'dart:typed_data';
import 'tile_request.dart';

abstract class TileProviderInterface {
  FutureOr<Uint8List?> renderTile(TileRequest request,
      {bool Function()? isCancelled});

  FutureOr<void> prepareTile(TileRequest request,
      {required bool Function() isCancelled}) {}
}
