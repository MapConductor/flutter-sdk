import 'dart:typed_data';
import 'tile_request.dart';

sealed class TileOutcome {
  const TileOutcome();
  const factory TileOutcome.tile(Uint8List bytes) = RenderedTile;
  const factory TileOutcome.empty() = EmptyTile;
  const factory TileOutcome.failed() = FailedTile;
  const factory TileOutcome.notFound() = MissingTile;
}

final class RenderedTile extends TileOutcome {
  const RenderedTile(this.bytes);
  final Uint8List bytes;
}

final class EmptyTile extends TileOutcome {
  const EmptyTile();
}

final class FailedTile extends TileOutcome {
  const FailedTile();
}

final class MissingTile extends TileOutcome {
  const MissingTile();
}

class TileRenderFailedError implements Exception {
  const TileRenderFailedError(this.routeId, this.request);

  final String routeId;
  final TileRequest request;

  @override
  String toString() =>
      'tile render failed: $routeId z=${request.z} x=${request.x} y=${request.y}';
}
