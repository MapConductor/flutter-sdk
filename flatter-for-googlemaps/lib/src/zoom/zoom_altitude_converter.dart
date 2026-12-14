import 'package:flatter_sdk_core/flatter_sdk_core.dart';

/// 統一ズーム（Google Maps 基準・256px タイル）⇄ 高度の変換。
///
/// このプロバイダのネイティブズームは統一ズームと同じ基準なのでオフセットは 0。
/// 換算式はコアの [WebMercatorZoomAltitudeConverter] にある。
class ZoomAltitudeConverter extends WebMercatorZoomAltitudeConverter {
  const ZoomAltitudeConverter({super.zoom0Altitude}) : super(zoomOffset: 0);
}
