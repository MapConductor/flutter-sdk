# MapConductor for Google Maps

Android の `android-for-googlemaps` に対応する Flutter パッケージです。状態とイベントは `flatter_sdk_core`、地図は公式プラグイン `google_maps_flutter`（Android / iOS / web）を使います。

```yaml
dependencies:
  flatter_for_googlemaps:
    path: ../flatter-for-googlemaps
```

```dart
import 'package:flatter_for_googlemaps/flatter_for_googlemaps.dart';

final tokyo = GeoPoint.fromLatLong(35.681236, 139.767125);
final state = GoogleMapViewState(
  mapDesignType: GoogleMapDesign.Normal,
  initialCameraPosition: MapCameraPosition(position: tokyo, zoom: 13),
);

final map = GoogleMapView(
  state: state,
  onMapReady: (controller) async {
    await controller.compositionMarkers([
      MarkerState(id: 'station', position: tokyo),
    ]);
  },
);
```

`MapLibreMapView` と同じ引数（`content`、`onMapReady`、`onCameraChanged`、`markerTiling` など）を受けます。地図デザインは `GoogleMapDesign.Normal / Satellite / Hybrid / Terrain / None / Custom(id)` で、id は Android の `GoogleMap.MAP_TYPE_*` と同じ値です。

## API キー

アプリ側で設定します（パッケージは何もしません）。

- Android: `AndroidManifest.xml` の `com.google.android.geo.API_KEY`。examples-app は gitignore 済みの `examples-app/secrets.properties`（`GOOGLE_MAPS_API_KEY=...`）から manifest placeholder で入れます。
- iOS: `GMSServices.provideAPIKey`。examples-app は gitignore 済みの `ios/Flutter/Secrets.xcconfig`（`GOOGLE_MAPS_API_KEY = ...`）→ Info.plist の `GMSApiKey` → AppDelegate で渡します。
- web: Maps JavaScript API をページに読み込みます。examples-app は `--dart-define=GOOGLE_MAPS_API_KEY=...`（または `--dart-define-from-file=secrets.json`）で起動時に読み込みます。

## Android との対応

ファイル配置・型名は Android と同じです（`dart tool/check_android_sdk.dart` で 30/30 が同じ配置）。

| Android | Flutter |
| --- | --- |
| `GoogleMapView`、`createGoogleMapViewController` | 同名。コントローラ、レジストリ（`MarkerRenderingSupportKey`、`RasterTilePreferenceKey`=256、`ClickPassthrough`=Degraded）も同じ |
| `GoogleMapViewHolder(mapView, map: GoogleMap)` | `map` は `GoogleMapPlatformMap`（下記） |
| マーカー / 円（Polygon で描く）/ ポリゴン（ネイティブの穴）/ ポリライン / GroundOverlay / TileOverlay | プラグインの `Marker` / `Polygon` / `Polyline` / `GroundOverlay` / `TileOverlay` |
| マーカーのタップはネイティブ（`dispatchNativeMarkerClick`）、他はコアのカスケード | 同じ（図形は `consumeTapEvents: false` で地図のタップへ） |
| ラスター: OkHttp でヘッダー付き取得、ローカルタイルは `GoogleLocalTileRequestQueue` | Dart の `TileProvider` で同じ（HttpClient / web は fetch、ローカルは `renderLocalTile`）。差し替え時に新旧を重ねて点滅を防ぐ処理も同じ |
| パディングは `CameraPaddingEmulation`、負の tilt は前方ターゲット | 同じ（`GOOGLE_VERTICAL_FOV` = 30） |

`flatter-marker-clustering` はレジストリの `MarkerRenderingSupport` から描画先を作るので、Google Maps でもそのまま動きます（グループごとのマーカーはネイティブの `Marker`）。

## Android と違うところ（理由）

- **`google_maps_flutter` の `GoogleMap` ウィジェットは使わない。** ウィジェットは地図上のオブジェクトをウィジェット引数の集合として持ち、自分が作っていないマーカーのイベントを受けると `UnknownMapObjectIdError` を投げます。Android の `GoogleMap` と同じ命令的な操作にするため、プラグインの platform interface（`buildViewWithConfiguration`、`updateMarkers` など）を直接使う `GoogleMapPlatformMap` を `holder.map` にしています。オブジェクトは不変値なので、同じ id の新しい値を送って更新し、同じマイクロタスク内の変更は 1 回のプラットフォーム呼び出しにまとめます。
- **投影が非同期。** Android の `Projection` は同期ですが、プラグインはチャネル越しです。同期の `toScreenOffset` はタップ時に候補マーカーを先に投影した値を返し（`withTapProjection`、MapLibre 版と同じ方式）、他は `toScreenOffsetAsync` を使います。単位は論理 px です（google_maps_flutter_android は物理 px を返すので Android だけ devicePixelRatio で割ります）。円の線幅分の半径補正は投影の代わりにズームから地上解像度を求めます。
- **カメラの読み出し。** プラグインにカメラの getter が無いので、移動イベントで受けた値を持ちます。iOS はプログラムからの移動でイベントを出さないことがあるため、停止時に `getZoomLevel` と画面中心で読み直します。可視領域（四隅）は 80 ms 間隔で読みます。
- **onMapLoaded 相当が無い。** 可視領域が広がりを持つまで待ってから初回カメラを通知します。
- **zIndex が int。** プラグインの zIndex は int なので `OverlayStacking.flatZIndex` を 1000 倍して丸めます（丸めるだけだと帯の中の順が潰れる）。マーカーはコアの `drawOrderIntOf` を使います。線幅も int（論理 px、密度はプラグインが掛ける）なので丸めます。
- **GroundOverlay の画像・範囲変更は作り直し。** プラグインの値は画像と範囲を変更できないので、新しい id で置き換えます。
- **失敗したタイル。** プラグインは失敗を NO_TILE（キャッシュされる）でしか返せないので、Android と同じくズーム確定時に `clearTileCache` で取り直します。`UrlTemplate` の min/maxZoom の外は要求しません。
- **ラスターのヘッダー規則は共有しない。** タイルはレイヤーごとのプロバイダが自分のヘッダーで取るので、MapLibre 版のプロセス共有の `RasterHeaderRuleSet` は使いません。web では User-Agent を設定できません（一度だけ警告）。
- **web の `animateCamera` は時間指定を無視**（google_maps_flutter_web の制限）。
- `MapViewStyle`（ベクタースタイル）は Google Maps では未対応です（android-sdk は vectortile のラスター化で描くが、Flutter 側に vectortile モジュールが無い）。

## テスト

```sh
flutter test            # カメラ変換、デザイン、z-index、タイル要求キュー（Android のテストを移植）など
cd ../examples-app
flutter test integration_test/catalog_test.dart -d DEVICE_ID --dart-define=MAP_PROVIDER=googlemap
```
