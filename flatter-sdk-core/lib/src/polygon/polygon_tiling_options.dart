class PolygonTilingOptions {
  const PolygonTilingOptions(
      {this.enabled = true,
      this.minPolygonCount = 2000,
      this.minVertexCount = 50000});
  static const Default = PolygonTilingOptions();
  static const Disabled = PolygonTilingOptions(enabled: false);

  final bool enabled;
  final int minPolygonCount;
  final int minVertexCount;

  bool shouldUseTiles(int polygonCount, int vertexCount) =>
      enabled &&
      (polygonCount >= minPolygonCount || vertexCount >= minVertexCount);
}
