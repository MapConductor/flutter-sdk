class TileRequest {
  const TileRequest(
      {required this.x, required this.y, required this.z, this.pixelRatio = 1});
  final int x;
  final int y;
  final int z;
  final int pixelRatio;
}
