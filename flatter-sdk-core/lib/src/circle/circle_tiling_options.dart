class CircleTilingOptions {
  const CircleTilingOptions({this.enabled = true, this.minCircleCount = 2001});
  static const Default = CircleTilingOptions();
  static const Disabled = CircleTilingOptions(enabled: false);

  final bool enabled;
  final int minCircleCount;

  bool shouldUseTiles(int circleCount) =>
      enabled && circleCount >= minCircleCount;
}
