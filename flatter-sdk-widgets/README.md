# MapConductor SDK Widgets (Flutter)

MapConductor の Flutter 版の UI 層です。`android-sdk/android-sdk-compose` に当たります。層の分け方は
MapConductor/parity の PLAN.md のとおりで、UI に依存しない部品は `flatter-sdk-core`、ここには
Flutter の widget だけを置きます。プロバイダ（`flatter_for_maplibre`、`flatter_for_googlemaps`）が
このパッケージを再公開するので、アプリはプロバイダを import すれば使えます。

```dart
MapLibreMapView(
  state: state,
  content: (scope) => scope
    ..marker(store)
    ..infoBubble(marker: store, child: Text(store.extra as String)),
)
```

## Android との対応

| android-sdk-compose | flatter-sdk-widgets | 役割 |
| --- | --- | --- |
| `info/InfoBubbleCompose.kt`（`MapViewScope.InfoBubble` / `InfoBubbleCustom`） | `lib/src/info/info_bubble_scope.dart`（`scope.infoBubble` / `infoBubbleCustom`） | `content` で吹き出しを宣言する |
| `info/DrawInfoBubble.kt` | `lib/src/info/info_bubble.dart`（`InfoBubble`） | 吹き出しの形を描く |
| `info/InfoWindowOverlay.kt`、`map/MapViewBase.kt` の吹き出し部分 | `lib/src/info/info_bubble_layer.dart`（`InfoBubbleLayer`、`InfoBubbleLayerHost`） | 吹き出しをマーカーに合わせて地図の上に置く |
| `map/MapAttributionOverlay.kt` | `lib/src/map/map_attribution_overlay.dart`（`MapAttributionOverlay`、`MapAttributions`） | 出典の帯を右下に出す |
| `marker/MarkerAnimationLayer.kt` | `lib/src/marker/marker_animation_layer.dart`（`MarkerAnimationLayer`） | Drop / Bounce を画面座標で描く |

吹き出しの位置の計算（`infoBubbleOffset`）、実行中のアニメーション（`MarkerAnimationStore`）、
吹き出しの受け口（`InfoBubbleHost`）は core にあります。`MapViewBinder` が `content` の吹き出しを
`InfoBubbleLayerHost` に渡し、マーカーがその場で動いたときに位置を直させます。

## Android と違うところ

- Dart には同名の関数の多重定義が無いので、`InfoBubble(marker = ...)` と `InfoBubble(position = ...)` は
  `infoBubble(marker: ...)` と `infoBubble(position: ...)` の 1 つにまとめています。位置だけの吹き出しは
  Android では乱数の id ですが、Flutter の `content` は再構築のたびに走るので、座標から id を作ります
  （`id:` で指定もできます）。
- 吹き出しの位置は非同期の投影（`toScreenOffsetAsync`）で求めます。カメラが動くと地図ビューが
  `updateAllLayouts` を呼びます。
- 出典の HTML は描かず、タグを外した文字にします（Android は TextView で HTML を描きます）。
