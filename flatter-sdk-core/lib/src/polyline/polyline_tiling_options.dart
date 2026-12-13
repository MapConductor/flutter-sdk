class PolylineTilingOptions {
  const PolylineTilingOptions(
      {this.enabled = true,
      this.minPolylineCount = 2000,
      this.minVertexCount = 50000});
  static const Default = PolylineTilingOptions();
  static const Disabled = PolylineTilingOptions(enabled: false);

  final bool enabled;
  final int minPolylineCount;
  final int minVertexCount;

  bool shouldUseTiles(int polylineCount, int vertexCount) =>
      enabled &&
      (polylineCount >= minPolylineCount || vertexCount >= minVertexCount);
}
