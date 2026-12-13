# MapConductor Examples · MapLibre

Android の `android-sdk/example-app` と同じ画面 ID を使う Flutter アプリです。地図エンジンは MapLibre 固定です。メニュー 43 件に、Android で直接遷移できる `raster-header` を加えています。起動時はハワイの店舗地図を表示します。左上のメニューから各ページを開けます。

## 起動

リポジトリのルートから実行します。既存のパッケージは `flatter-sdk/flatter-for-maplibre` と `flatter-sdk/flatter-sdk-core` のまま参照しています。iOS の最低バージョンは 15.5 です。

```sh
cd flutter-sdk/examples-app
flutter pub get
flutter run -d DEVICE_ID
flutter run -d DEVICE_ID --route /polygon-hole
```

Android は `adb shell am start -n com.mapconductor.flutter.examples/.MainActivity --es page marker-basic` でも起動できます。アプリ起動時に指定した画面が店舗地図の上に開きます。

## 原版との対応

| ページ | 内容 |
| --- | --- |
| Map | Android の DemoData.kt から抽出したハワイの25店舗、4種類の画像、ドラッグ、店舗情報と Get Directions |
| カメラ | パリの傾斜、ジェスチャー別の設定、5都市の移動、範囲調整、地図スタイル、可視領域、投影と逆投影、2地図の同期、移動制限 |
| Info Bubble・Marker | サンフランシスコの吹き出し、色と大きさ、マーカー16例、松本のラベル位置、ハワイのアニメーション、郵便局・街路樹 |
| 図形・画像 | ハワイの円と折れ線、空港間の経路、函館・札幌・カリフォルニアの多角形、六角形、矩形、大学の航空写真 |
| 大量データ | 米国のアンテナ、ボストンの建物・道路、郵便局ヒートマップ |
| タイル | NASAと地理院のラスター、Shortbreadベクター地図、スタイル調整、範囲保存、フィレンツェとホイットニー山のPMTiles |
| ファイル・クラウド | ドバイ、鉄道GeoJSON、東京のKML、GBIFクエリ |

GBIFの接続先はFlutter起動時に `--dart-define=MC_CLOUD_ENDPOINT=https://...` で指定します。未設定時の案内文はAndroid原版を維持しています。FlutterはAndroidの `secrets.properties` を直接読みません。

## 実機テスト

[Pixel 5a と iPad Pro の画面別テスト結果](TEST_RESULTS.md)

```sh
flutter analyze
flutter test test
flutter test integration_test/catalog_test.dart -d DEVICE_ID --dart-define=LIVE=true -r expanded
flutter test integration_test/adapter_test.dart -d DEVICE_ID -r expanded
```

`catalog_test.dart` は画面 ID ごとに画面を構築します。テストによってはコールバックを直接呼び出します。図形の内外判定、カメラ、レイヤー、端末内のタイル要求などを検証します。任意の画面に絞る場合は `--dart-define=ONLY=pmtiles,offline-map` を追加します。LIVE を省くと背景は単色で、オフライン保存はテスト用データを使います。地理院ラスターや地名フォントなどの外部通信は残ります。複数端末で同じ Flutter の作業ディレクトリを使う場合はテストを順に実行してください。

## Web（Flutter web）

```sh
flutter run -d chrome
flutter run -d chrome --route /pmtiles     # URL では http://localhost:PORT/#/pmtiles
flutter build web
```

44 画面すべてが web でも動きます。`dart:io` を使っていた部分（HTTP、一時ファイル、ループバックのタイル配信）は `lib/platform/` に寄せ、Android / iOS は従来どおり `dart:io`、web はブラウザの `fetch`・メモリ・SDK の `LocalTileServer`（`mc-local-tile://`）を使います。web だけの制限は次のとおりです。

| 画面 | web での扱い | 理由 |
| --- | --- | --- |
| `map-basic` の Get Directions | Google マップの経路 URL を新しいタブで開きます | ブラウザには Android の intent / iOS のマップ連携がありません |
| `offline-map` | 動作します。保存したパッケージはそのタブのメモリだけに残り、再読み込みで消えます | ページからはファイルシステムに書けません。配信元（OSM Shortbread、VersaTiles）は CORS を許可しています |
| `pmtiles` | 動作します（範囲取得、MVT・WebP 表示、範囲保存、機内モード）。保存したアーカイブとフォントはメモリのみです | 同上。`Content-Range` が CORS で公開されない配信元では長さの一致で範囲応答を確かめます |
| `raster-header` | `X-Map-Test` の受信表示まで動作します。受け手はページ内の `fetch` の代役です | ページはソケットを開けないので、ローカルのタイルサーバーを立てられません。`userAgent` はブラウザが上書きを許さないため送られません |
| `gbif-japan` | 未設定時の案内表示は同じです。接続先を指定する場合、そのプロキシが CORS を許可している必要があります | ブラウザの `fetch` は CORS に従います |

統合テストは chromedriver（Chrome と同じメジャーバージョン）を `--port=4444` で起動してから `flutter drive` で実行します。web では `debugPrint` が端末に出ないため、画面ごとの結果は `build/integration_response_data.json` に書き出します（全画面が通ったときのみ）。`adapter_test.dart` は `dart:io` を使うため Android / iOS 専用です。

```sh
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/catalog_test.dart \
  -d web-server --browser-name=chrome --headless --browser-dimension=1280,900 \
  --dart-define=LIVE=true
```

## Android 版との相違点

- MapLibre専用です。同期画面も両側がMapLibreです。店舗地図以外は共通のDemoStateとページ別のDart拡張を使っており、Kotlinの全クラスと一対一には対応していません。
- 描画順、文字組み、ボタンの配置、独自アイコン、吹き出しの形状には差があります。経路案内の外部アプリ起動は未検証です。
- 郵便局のクラスタ、ヒートマップ、街路樹、ボストン、鉄道はMapLibreのレイヤーを直接利用します。街路樹・市全域の建物・道路・鉄道は表示範囲による絞り込みがあります。ボストンのTilesとNativeの比較、読み込み統計、属性表示、凡例は未完です。アンテナはメルカトル投影による近似です。
- Vector TileはMapLibreでベクタースタイルを直接描画します。256pxと512pxの端末内ラスタライズは未移植で、選択は無効です。スタイルの分類や色調整はDart側の実装です。
- Offline MapはShortbreadのズーム0〜14を取得します。保存するグリフは表示時に取得できた範囲です。保存先はアプリの一時領域で、OSによって消える場合があります。機内モードはこのページのローカル配信処理で通信を抑止する設定です。
- PMTilesは同梱ファイルのディレクトリを使ってHTTP範囲取得を行い、失敗時には同じサンプルの同梱タイルを使います。保存時は両形式ともPMTiles v3を生成します。フィレンツェの地名用フォントは基本ラテン文字と表示時に取得した範囲を保存します。
- GBIFはプロキシ未設定状態をテストしています。Firebase App Check、種名の追加取得、実サービスでの応答検証が残っています。

## データ

`python3 tool/import.py` で Android プロジェクトからメニュー、郵便局、鉄道、KML、街路樹、アンテナ、ボストン、大学画像とスタイルを更新できます。続いて `dart format lib/catalog.dart` を実行します。

- 国土数値情報の郵便局・[鉄道データ](assets/rail.md)、地理院タイル、東京都の街路樹、[OpenCellID](assets/antennas/README.md)（CC BY-SA 4.0）、Overture Maps / OpenStreetMap / TomTom（ODbL）、Analyze Boston。各バイナリの形式は Android サンプルに従います。
- [フィレンツェ](https://pmtiles.io/protomaps%28vector%29ODbL_firenze.pmtiles) は Protomaps と © OpenStreetMap contributors（[ODbL](https://www.openstreetmap.org/copyright)）、[ホイットニー山](https://pmtiles.io/usgs-mt-whitney-8-15-webp-512.pmtiles) は USGS。どちらも Android サンプルと同じ配信元のアーカイブです。
- [VersaTiles Colorful](https://tiles.versatiles.org/assets/styles/colorful/style.json) のCC0スタイルを同梱し、OpenStreetMapのShortbreadタイルを使用します。
- 店舗、マーカー、図形はそれぞれ `python3 tool/basic.py`、`python3 tool/markers.py`、`python3 tool/geometry.py` で原版から再抽出できます。

## 実機での追加確認

Pixel 5a の通常起動版でハワイの店舗地図を開き、PMTiles画面でフィレンツェの地名と道路、ホイットニー山の範囲選択を確認しました。ホイットニー山では35タイルを保存し、アプリ内の Airplane mode を有効にして地形図の再表示を確認しました。切り替え中は一時的に地図が黒くなり、データのない上端には黒い余白が残ります。

画面別レポートは、両端末の全経路のログと任意の再検証ログから作成できます。

```sh
python3 tool/report.py pixel.log ipad.log pixel-rerun.log ipad-rerun.log > TEST_RESULTS.md
```

### マーカーの再検証

ラベル合成の修正後、Pixel 5a と iPad Pro 11 インチで次の12ページを再実行しました。両端末で対象の自動テストが通りました。

- `map-basic`、`marker-basic`、`marker-label-position`
- `simple-info-bubble`、`styled-info-bubble`、`rich-content-info-bubble`、`multiple-info-bubbles`
- `groundImage`、`polyline`、`polygon`、`polygon-hole`、`rectangle`

`marker-label-position` では上段中央のラベル中心を画面座標に変換し、マップのタップ処理に渡して選択と吹き出しの表示を検証します。Pixel の通常起動版では左上と下段中央のピンの外側にある文字をタップして選択を確認しました。Android 版とのピクセル単位の画像比較は実施していません。

### マーカーのファイル対応

Android の `example-app` と同じページ名で以下のファイルを参照できます。

| Android | Flutter |
| --- | --- |
| MarkerBasicMapComponent.kt | [marker_basic_map_component.dart](lib/pages/marker/icons/marker_basic_map_component.dart) |
| MarkerLabelPositionPage.kt | [marker_label_position_page.dart](lib/pages/marker/labelposition/marker_label_position_page.dart) |
| AnimationMapComponent.kt | [animation_map_component.dart](lib/pages/marker/animation/animation_map_component.dart) |

サンプルの選択状態と吹き出しの共通処理は [marker_pages.dart](lib/pages/marker_pages.dart) にあります。アイコンの描画実装と Android 版のファイル対応は [flatter-icons](../../flatter-sdk/flatter-icons/README.md) を参照してください。
