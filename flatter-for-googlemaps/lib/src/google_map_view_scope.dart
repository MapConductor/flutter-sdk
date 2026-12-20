import 'package:flatter_sdk_core/flatter_sdk_core.dart';

/// android-sdk の `GoogleMapViewScope`。GoogleMapView.content が宣言する
/// オーバーレイを集める。集めたものは MapViewBinder がコレクタへ渡す。
///
/// 他の地図SDKにはない機能（StreetViewなど）は、ここで定義する。
class GoogleMapViewScope extends MapViewScope {}
