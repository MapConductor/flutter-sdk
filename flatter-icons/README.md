# MapConductor Flutter Icons

Flutter の地図エンジン間で共有するマーカー描画です。公開 API は `package:flatter_icons/flatter_icons.dart` から利用できます。`flatter_for_maplibre` も同じ型を公開しています。描画は `dart:ui` だけを使い、Android、iOS、Flutter web で動作します（文字の組版は各プラットフォームのフォントに従います）。

```dart
final pin = DefaultMarkerIcon(label: '信州大学', labelPosition: 'left top');
final unlabeled = pin.copy(label: null);
final flag = FlagIcon(fillColor: const Color(0xff00ff00));
final state = MarkerState(
  position: GeoPoint.fromLatLong(36.2526, 137.9828),
  icon: flag,
);
```

## Android 版と同時に変更する場所

Android のパスは各モジュールの `src/main/java/com/mapconductor/`、Dart のパスは各パッケージの `lib/src/` からの相対パスです。

| Android | Dart |
| --- | --- |
| android-sdk-core の core/marker/AbstractDefaultIcon.kt | [marker/abstract_default_icon.dart](lib/src/marker/abstract_default_icon.dart) |
| core/marker/ColorDefaultIcon.kt | [marker/color_default_icon.dart](lib/src/marker/color_default_icon.dart) |
| core/marker/DrawableDefaultIcon.kt | [marker/drawable_default_icon.dart](lib/src/marker/drawable_default_icon.dart) |
| core/marker/ImageDefaultIcon.kt | [marker/image_default_icon.dart](lib/src/marker/image_default_icon.dart) |
| core/marker/ImageIcon.kt | [marker/image_icon.dart](lib/src/marker/image_icon.dart) |
| core/marker/MarkerTileLabel.kt の文字計測と描画 | [marker/label_typesetter.dart](lib/src/marker/label_typesetter.dart) |
| core/marker/MarkerTileLabel.kt の配置計算 | [flatter-sdk-core の marker/icon_label_layout.dart](../flatter-sdk-core/lib/src/marker/icon_label_layout.dart) |
| android-icons の icons/CircleIcon.kt | [icons/circle_icon.dart](lib/src/icons/circle_icon.dart) |
| icons/FlagIcon.kt | [icons/flag_icon.dart](lib/src/icons/flag_icon.dart) |
| icons/RoundInfoBubbleIcon.kt | [icons/round_info_bubble_icon.dart](lib/src/icons/round_info_bubble_icon.dart) |
| icons/RightTailInfoBubbleIcon.kt | [icons/right_tail_info_bubble_icon.dart](lib/src/icons/right_tail_info_bubble_icon.dart) |
| android-for-maplibre の maplibre/marker/MapLibreMarkerController.kt | [marker/maplibre_marker_controller.dart](../flatter-for-maplibre/lib/src/marker/maplibre_marker_controller.dart) |
| maplibre/marker/MapLibreMarkerOverlayRenderer.kt | [marker/maplibre_marker_overlay_renderer.dart](../flatter-for-maplibre/lib/src/marker/maplibre_marker_overlay_renderer.dart) |

## Flutter 固有の処理

- 純粋な Dart で実行できる配置と状態管理は `flatter-sdk-core` に置きます。Flutter の画像・フォントを扱う実装はこのパッケージにあります。
- `MarkerState` にアイコンを直接渡すと、コントローラーがローカル画像の準備を待って描画します。PNG を直接使うときは `await icon.ready` の後に `icon.toBitmapIcon()` を呼びます。URL のダウンロードは独立して進みます。
- 円と旗の図形は各クラスにあります。料金と所要時間の吹き出しの共通描画は [icons/custom_icons.dart](lib/src/icons/custom_icons.dart) の `_bubble` にあります。
- 描画とコピーのテストはこのディレクトリで `flutter test`、配置とコントローラーのテストは `../flatter-sdk-core` で `dart test` を実行します。

## アイコンパックの更新

`android-sdk/android-icons*/artwork/manifest.json` と、そこに列挙された SVG が原本です。[生成ツール](tool/generate_icon_packs.dart) は同じワークスペースの Android 版を読みます。生成した Dart ファイルを直接編集する必要はありません。

```sh
cd flatter-sdk/flatter-icons
dart tool/generate_icon_packs.dart
dart tool/generate_icon_packs.dart --check
flutter test
```

`--check` は書き込まずに差分を検出し、生成物が古い場合にエラーを返します。`CommonMapIcons`、`JapanMapIcons`、`UnitedStatesMapIcons`、`WeatherMapIcons` の各定義を [PinGlyphIcon](lib/src/icons/pin_glyph_icon.dart) で描画できます。

```dart
final hospital = PinGlyphIcon(glyph: CommonMapIcons.hospital);
```

[MapIconGlyph](lib/src/icons/map_icon_glyph.dart) のパスは Android のパック生成ツールと同じ絶対座標の M、L、C、Z に対応します。任意の SVG 全体を読み込む機能はありません。パックの新設時は [描画テスト](test/map_icon_glyph_test.dart) の検証対象にもコレクションを追加してください。
