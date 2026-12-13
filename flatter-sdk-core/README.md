# MapConductor Dart Core

Flutter プロジェクトから利用できる純 Dart パッケージです。移植済みのコードは `android-sdk/android-sdk-core/src/main/java/com/mapconductor/core` に対応させています。ファイル名は Dart の `snake_case`、クラス名・公開メンバー名・引数名は Kotlin 版を基準とします。名前付き引数には Dart の `name: value` を使います。

```yaml
dependencies:
  flatter_sdk_core:
    path: ../flatter-sdk-core
```

```dart
import 'package:flatter_sdk_core/flatter_sdk_core.dart';

void main() {
  final tokyo = GeoPoint.fromLatLong(35.681236, 139.767125);
  final ProjectedPoint point = WebMercator.project(tokyo);
  final camera = MapCameraPosition(position: tokyo, zoom: 12);
  print('${point.x}, ${point.y}, zoom=${camera.zoom}');
}
```

## Kotlin 版との対応

| Android のパッケージ | Dart のディレクトリ | 対応する機能 |
| --- | --- | --- |
| `features` | `lib/src/features` | `GeoPoint`、`GeoRectBounds` |
| `projection` | `lib/src/projection` | `ProjectionInterface`、`ProjectedPoint`、`WebMercator`、`WGS84`、座標系、画面座標との相互変換 |
| `map` | `lib/src/map` | 地図ホルダー、カメラ位置、方位、部分パディング、パディングのエミュレーション、可視領域、地図状態、サービス登録、スタイルの差分適用と再読み込み |
| `spherical`、`zoom` | `lib/src/spherical`、`lib/src/zoom` | 球面・楕円体の測地計算、平面補間、経路の密度化と最近点、日付変更線での分割、ズーム・高度換算 |
| `geocell`、`marker` | `lib/src/geocell`、`lib/src/marker` | 六角形セル、マーカー状態、空間検索、描画順、PNG タイル、ネイティブ描画への接続、画面座標での当たり判定 |
| コアルート | `lib/src` | オーバーレイの収集、状態変更通知、追加通知 |
| `circle`、`polygon`、`polyline` | 対応する `lib/src` ディレクトリ | 状態、描画オブジェクトとの対応、当たり判定 |
| `rectangle` | `lib/src/rectangle` | 矩形の状態とポリゴンへの変換 |
| `geometry` | `lib/src/geometry` | リングの密度化、ポリラインの分割 |
| `groundimage` | `lib/src/groundimage` | 画像の状態、URL 読み込み、地理範囲内の当たり判定 |
| `raster` | `lib/src/raster` | レイヤーの状態、配信元、宛先別のヘッダー規則、独立マウントとスタイル再適用 |
| `controller` | `lib/src/controller` | 登録と種別別の配送、ネイティブ描画ハンドルの同期、当たり判定の配送順、重なり順 |
| `shapetile` | `lib/src/shapetile` | 図形タイル用の空間索引、描画命令、PNG 生成、タイルキャッシュ |
| `tileserver` | `lib/src/tileserver` | タイル要求、準備・描画インターフェース、ネイティブのループバック HTTP、web のプロセス内応答 |

## 対応範囲

- 可視領域は `MapViewHolderInterface.buildVisibleRegion` で組み立てます。ビューポートサイズはドライバーの `viewportSizePx()` か呼び出し側の `size:` で指定します。
- 六角形セルの集計は Kotlin 版と同じく `List<MarkerState>` を受け取ります。画像とカラーは、Dart 側でそれぞれエンコード済み画像バイト列と ARGB 整数を使います。
- タイルサーバーは Android / iOS では Dart IO のループバック HTTP、Flutter web ではプロセス内の応答で動作します（下記「Flutter web」）。起動と描画は `Future` を返します。画像 URL の既定ローダーはネイティブで HTTP、HTTPS、file、data、ブラウザでは HTTP、HTTPS（`fetch`、CORS に従う）、blob、data に対応します。
- ネイティブ描画はプロバイダーのレンダラー実装を受け取ります。マーカーの既定アイコンもプロバイダーから供給します。コントローラーとコールバックはフェイクレンダラーで検証しています。
- 地図 SDK ごとのドライバー、ソフトウェア描画に対する GPU 最適化、ファイルベースの図形格納、スタイルコンパイラーやラスタライザーへの接続、ジェスチャーと描画の実機テストには未移植部分があります。

## Flutter web

`dart:io` を使う部分は条件付き import で切り替えています。公開 API はプラットフォームで変わりません。

| 部分 | Android / iOS | Web |
| --- | --- | --- |
| `LocalTileServer` | `http://127.0.0.1:<port>` のループバック HTTP | `mc-local-tile://s<n>` を配り、`LocalTileServer.resolveInProcess` がプロセス内で応答します。経路・`TileProviderInterface`・応答の意味（空き＝透明 PNG の 200、描画失敗・取り消し＝503、未知の経路＝404）は HTTP 版と同じです。地図ライブラリ側がこのスキームを受け付ける必要があり、MapLibre は `flatter_for_maplibre` が `maplibregl.addProtocol` で登録します（react-sdk の `mc-local-tile` と同じ方式）。`registerFiles` はディスクを読めないので `fallback` だけで応答します |
| マーカーアイコン PNG の展開 | `dart:io` の zlib | package:archive の純 Dart 実装 |
| タイル PNG の圧縮 | `dart:io` の zlib | package:archive の deflate（レベル 1）。256 px の空タイルは約 1.2 KB |
| 画像 URL（`ImageIcon.imageUrl`、`GroundImageState`） | HttpClient / file | ブラウザの `fetch`。配信元が CORS を許可している必要があります。file は読めません |
| 円タイルのファイル格納 | 一時ディレクトリ | メモリ（従来どおり） |

`LocalTileServer.inProcessScheme`、`resolveInProcess`、`LocalTileResponse`、`RasterHeaderRuleSet.warnUserAgentUnsupportedOnWeb` はドライバー向け（`@InternalMapConductorApi`）です。web の経路は `flutter test --platform chrome test/web` で検証します。

## 図形タイル

円・ポリゴン・ポリラインのコントローラーに対応する `tiler` を設定すると、条件を満たす図形がタイル経路に切り替わります。ドライバーは `onTemplate` で通知された URL を対応するラスターとしてマウントし、`null` でアンマウントします。元の図形状態でタップを判定します。

Dart の既定レンダラーは描画命令をソフトウェアで PNG に変換します。Android の GPU レンダラーとのピクセル単位の一致と、実機での描画性能は未検証です。

## マーカータイル

`AbstractMarkerController` に `MarkerTileSet` を渡すと、しきい値以上の静的マーカーを PNG タイルとして配信します。ドライバーは `onTemplateChanged` で通知された URL をラスターとしてマウント・更新し、`null` でアンマウントします。ドラッグ可能なマーカーとアニメーション付きマーカーはネイティブ描画を使います。

`MarkerIngestionEngine` は ID ごとに描画状態を比較し、ネイティブハンドルの追加・変更・削除とタイル担当の切り替えを行います。同じ見た目でコールバックだけが変わる再構成ではタイル URL を維持します。非同期でアイコンが読み込まれた場合は URL を更新します。

ラベルを本体と分けて描く場合、アイコンで `MarkerTileIconParts` を実装し、ドライバーで組版したラベル PNG を渡します。Web で `MarkerTileRenderer` を直接使う場合は `decodeImage` を渡します。Android の Canvas と Dart のソフトウェア描画のピクセル一致、デバッグタイルの座標テキスト、プロバイダー固有の描画実装と実機検証は残っています。

## マーカー描画戦略

`StrategyMarkerController` は `MarkerRenderingStrategyInterface` に描画とカメラ更新を委譲します。`AbstractViewportStrategy` は画面外の状態を保持し、表示範囲に応じてネイティブ描画を追加・削除します。ドライバーは `DefaultMarkerEventController` からクリックとドラッグを配送できます。`AbstractMarkerOverlayRenderer` はカメラの向きが落ち着いた後に描画順を再計算するためのフレームを保持します。

`MarkerViewportSwitch` はプロバイダー内部でタイルレイヤーとネイティブ描画を切り替えるための部品です。しきい値は Android と同じ既定値で、SDK の `MarkerTilingOptions.viewport` も Android と同じく無効に固定しています。

## スタイル

ドライバーは `StyleMutationTarget` を実装し、`StyleMutationStore` を `VectorStyleMutationSupportKey` で登録します。地図のスタイル読み込みを `BaseMapViewController.notifyStyleLoaded()` へ通知し、`MapViewStyleHost.onStyleLoaded` からストアの再適用を呼びます。スタイルのインストール、更新、取り消しは `MapViewStyleHost.apply` で管理します。

## 検証

```sh
dart pub get
dart analyze
dart test
flutter test --platform chrome test/web   # web の経路（タイル応答、PNG 展開・圧縮、画像取得）
```

`test/resources` の投影・グリッド・ズームの期待値は Android コアのテストデータを使用しています。
