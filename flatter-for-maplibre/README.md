# MapConductor for MapLibre

Android の `android-for-maplibre` に対応する Flutter パッケージです。状態とイベントは `flatter_sdk_core`、MapLibre Native との通信は `maplibre_gl` を使います。

```yaml
dependencies:
  flatter_for_maplibre:
    path: ../flatter-for-maplibre
```

```dart
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';

final tokyo = GeoPoint.fromLatLong(35.681236, 139.767125);
final state = MapLibreViewState(
  initialCameraPosition: MapCameraPosition(position: tokyo, zoom: 13),
);

final map = MapLibreMapView(
  state: state,
  onMapReady: (controller) async {
    await controller.compositionMarkers([
      MarkerState(id: 'station', position: tokyo),
    ]);
  },
);
```

`onMapReady` は、ネイティブスタイルとコアのオーバーレイ描画が利用可能になってから呼ばれます。地図デザインの変更には `state.mapDesignType` を使います。カメラ操作は `state.moveCameraTo` と `state.fitBounds`、座標の実測変換は `controller.holder.toScreenOffsetAsync` と `fromScreenOffset` を使います。

## Android との対応

| Android | Flutter |
| --- | --- |
| `MapLibreMapView`、`MapLibreViewStateImpl` | `MapLibreMapView`、`MapLibreViewState` |
| カメラ、可視領域、ズーム変換、地図ベアリング | コア型と MapLibre Native を相互変換 |
| マーカーとドラッグ | GeoJSON シンボル、コアのクリック判定、ネイティブのドラッグイベント |
| 円、ポリゴン、ポリライン | GeoJSON の塗りと線、コアのジオメトリとタイル処理 |
| グラウンド画像、ラスター | MapLibre の画像・ラスターソース、スタイル更新後の復元 |
| レイヤー順、スタイル差分 | コアのレイヤー帯、`MapLibreStyleMutationTarget` |

Android アプリではインターネット権限と、PNG タイル配信に使うループバック HTTP を許可します。[example の設定](example/android/app/src/main/res/xml/mapconductor_network_security.xml) は許可先を `127.0.0.1` と `localhost` に限定しています。`enableLocalTiles: false` の場合はネイティブ描画を利用できます。

Android の MapViewScope に対応する宣言形式では、`MapLibreMapView(state: state, content: (scope) => scope.marker(marker))` のように指定します。`content` は再構築のたびに全オーバーレイを宣言します。省略した要素は削除されるため、同じ地図で命令形式の composition と併用する際は注意してください。標準ピンは Android のパスから生成した 48 × 48 の PNG です。

iOS のサンプルは iOS 15.5 以上を対象とし、ローカル配信には Info.plist の NSAllowsLocalNetworking を指定しています。Dart アダプターのスタイル変更は Flutter プラグイン経由で順番に実行します。

## ラスターのヘッダーと状態保存

Android と iOS では `RasterLayerState.userAgent` と `extraHeaders` をコアの配信先ルールに従って適用します。MapLibre Native の HTTP クライアントはプロセスで共有され、同じホストとポートに一致するリクエストにも適用されます。複数のルールが一致すると先頭のルールを使います。最後の規則を解除すると Android は既定クライアント、iOS は以前のネットワークデリゲートに戻ります。プラグイン独自の HTTP クライアント設定との併用は未検証です。

Flutter の状態復元にはアプリの `restorationScopeId` と各 `MapLibreMapView` の一意な `restorationId` を指定します。`MapLibreMapViewSaver` はデザイン、帰属表示条件、カメラ、ジェスチャー設定を保存します。オーバーレイは `onMapReady` で再構成します。

## 実機で検証する

```sh
flutter analyze
cd example
flutter devices
flutter test integration_test/maplibre_device_test.dart -d DEVICE_ID
flutter run -d DEVICE_ID
```

統合テストは外部地図サーバーを使わないスタイルで、座標変換、MapLibre の描画済みフィーチャー、タイル配信、スタイル再読み込み後のオーバーレイ復元を検証します。サンプルを同様のオフラインスタイルで表示するには `flutter run` に `--dart-define=MAPCONDUCTOR_OFFLINE_DEMO=true` を追加します。

### 実機で確認した範囲

Pixel 5a と iPad Pro（11インチ）で上記の統合テストが成功しました。宣言したマーカーの追加・削除、座標の往復変換、描画済みマーカーの検索、タップ処理、図形と画像のレイヤー順、ローカルタイル、配信先ごとの HTTP ヘッダー、スタイル復元、カメラ、アニメーションの開始・終了を検証しています。タップはコントローラーに座標を渡して検証しています。指による操作や端末間の描画の一致はこのテストでは判定しません。

## マーカーのラベル

```dart
final marker = MarkerState(
  id: 'university',
  position: GeoPoint.fromLatLong(36.2526, 137.9828),
  icon: DefaultMarkerIcon(label: '信州大学', labelPosition: 'left top'),
);
```

通常のシンボルはピンと文字を1枚の PNG に合成します。タイルでは `tileParts()` が本体と文字を別々に返します。ラベルによって画像が広がると、`anchor` と `infoAnchor` は拡張後の画像に対する比率に変換されます。タップ判定にも拡張後の大きさを使います。

`labelPosition` の既定値は `center center` です。`left`、`right`、`top`、`bottom` は順不同です。縦書きには `labelWritingMode: 'vertical-rl'` または `'vertical-lr'` を指定します。文字の計測と描画には Flutter の TextPainter を使うため、フォントと文字幅には端末差があります。

Android の drawable リソースは `DrawableDefaultIcon(asset: ...)`、画像データは `ImageDefaultIcon(image: ...)`、矩形画像は `ImageIcon` に対応します。Flutter の同名クラスもインポートする場合はパッケージに別名を付けてください。PNG が必要な場合は `await icon.ready` を使えます。`ImageIcon(imageUrl: ...)` では初期画像の用意とダウンロードは別で、読み込み中は透明な本体にラベルを描きます。読み込みが成功するとマーカーを再描画します。

`CircleIcon`、`FlagIcon`、`RoundInfoBubbleIcon`、`RightTailInfoBubbleIcon` は `CircleIcon(...)` のように直接作成できます。既存の `await CircleIcon.create(...)` も利用できます。各クラスの実装場所は [Android 版との対応表](../flatter-icons/README.md) にまとめています。

## 図形の実装と Android 版の対応

Android の `android-for-maplibre/src/main/java/com/mapconductor/maplibre/` と Dart の `lib/src/` に同じ図形別ディレクトリがあります。クラス名は共通で、Dart のファイル名では `MapLibre` を `maplibre` と表記します。

| 対象 | Dart の実装 | 内容 |
| --- | --- | --- |
| 円 | [circle](lib/src/circle) | 指定のない描画順を中心座標から決定。緯度・経度からの計算はタイルと共通 |
| ポリライン | [polyline](lib/src/polyline) | `zIndex` が 0 の場合、整数の `extra` を描画順に使用 |
| ポリゴン | [polygon](lib/src/polygon) | 塗りを Polygon、外周を LineString として別々に更新・削除。穴には線を引かない |
| 図形の共通処理 | [maplibre_shape_overlay_renderer.dart](lib/src/maplibre_shape_overlay_renderer.dart) | GeoJSON ソースの更新と Flutter プラグインの呼び出し |

外周と穴の経度を連続させる処理は [overlay_geometry.dart](../flatter-sdk-core/lib/src/geometry/overlay_geometry.dart) にあります。MapLibre のネイティブ描画では複数の穴を [unionHoles()](../flatter-sdk-core/lib/src/polygon/polygon_union.dart) で結合してから座標変換します。結合は Android 同様に経度・緯度平面上で行うため、極域や日付変更線をまたいで重なる穴では球面上の和集合と異なる場合があります。

### 対応ファイルの確認

`flatter-sdk` で以下を実行できます。隣に `android-sdk` がある環境を想定しています。

```sh
dart tool/check_android_shapes.dart
```

図形3種のクラス名・ファイル配置・Dart の part 宣言と、両コアにある4つのテストデータを比較します。動作の一致は別途テストで確認します。Android のテストデータを正として Dart の4ファイルを上書きするときだけ `--sync-fixtures` を付けてください。
