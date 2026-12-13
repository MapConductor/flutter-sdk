class MarkerViewportPolicy {
  MarkerViewportPolicy({
    this.enabled = true,
    this.nativeMaxCount = 500,
    this.tileMinCount = 600,
    this.minZoom = 0,
    this.expandMargin = 0.2,
    this.settleDelayMillis = 150,
    this.onModeChanged,
  }) {
    if (tileMinCount <= nativeMaxCount) {
      throw ArgumentError.value(
          tileMinCount, 'tileMinCount', 'Must be greater than nativeMaxCount');
    }
  }

  static final Default = MarkerViewportPolicy();
  static final Disabled = MarkerViewportPolicy(enabled: false);

  final bool enabled;
  final int nativeMaxCount;
  final int tileMinCount;
  final double minZoom;
  final double expandMargin;
  final int settleDelayMillis;
  final void Function(bool isNative, int promotedCount)? onModeChanged;
}
