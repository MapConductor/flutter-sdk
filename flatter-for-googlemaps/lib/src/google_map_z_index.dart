import 'package:flatter_sdk_core/flatter_sdk_core.dart';

/// Kotlin's `Int.MIN_VALUE`: the bottom of a band (the tile layers).
const INT_MIN_VALUE = -2147483648;

/// The plugin's z-index for [OverlayStacking.flatZIndex].
///
/// Google stacks tile overlays, ground overlays, polygons, circles and
/// polylines on one z-index (markers always above), so android-sdk assigns
/// band-ordered float values. The plugin takes an int, so the float is
/// scaled by 1000 before rounding: within a band the app's zIndex keeps its
/// order (rounding the float itself would merge most values into one).
int googleZIndex(OverlayKind kind, int zIndex) =>
    (OverlayStacking.flatZIndex(kind, zIndex) * 1000).round();
