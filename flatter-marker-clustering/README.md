# MapConductor Marker Clustering (Flutter)

`android-sdk/android-marker-clustering` の Flutter 版です。ファイルは Kotlin の
`com/mapconductor/marker/clustering/*.kt` と 1 対 1 で、`lib/src/` に snake_case で
置いています（`ClusterPlanner.kt` → `cluster_planner.dart`）。クラス名・引数名・
既定値・アルゴリズムは Kotlin 版と同じです。プロバイダに依存せず、地図のサービス
レジストリにある `MarkerRenderingSupport` を使って描きます（MapLibre は
`flatter_for_maplibre` が登録します）。Android、iOS、Flutter web で同じように動きます
（web ではクラスタのタイルが `mc-local-tile://` 経由でプロセス内に配信されます）。

```yaml
dependencies:
  flatter_marker_clustering:
    path: ../flatter-marker-clustering
```

## Kotlin との対応

| Kotlin (Compose) | Dart (Flutter) |
| --- | --- |
| `MapView(state) { … }` | `MapLibreMapView(state: state, content: (scope) { … })` |
| `MarkerClusterGroup(state = s, markers = list)` | `scope.markerClusterGroup(state: s, markers: list)` |
| `MarkerClusterGroup(state = s) { Marker(a) }` | `scope.markerClusterGroup(state: s, content: (group) { group.marker(a); })` |
| `MarkerClusterGroup(clusterRadiusPx = 80.0, markers = list)` | `scope.markerClusterGroup(clusterRadiusPx: 80, markers: list)` |
| `remember { MarkerClusterGroupState(…) }` | 状態を持つ `State` のフィールドで `MarkerClusterGroupState(…)` |
| `state.debugHullPolygons = true`（再コンポーズ） | `state.debugHullPolygons = true`（`ChangeNotifier`。地図の content が走り直す） |
| `Color` / `Dp` / `Long` ミリ秒 | `Color` / 論理 px の `double` / `int` ミリ秒 |
| `key(id) { MarkerClusterGroup(…) }` | `scope.markerClusterGroup(key: id, …)` |

```dart
final clusterState = MarkerClusterGroupState(
  clusterRadiusPx: 80,
  enableZoomAnimation: true,
  onClusterClick: (cluster) => print(cluster.markerIds),
);

MapLibreMapView(
  state: mapState,
  content: (scope) {
    scope.markerClusterGroup(state: clusterState, markers: markers);
  },
);
```

Kotlin の 4 つのオーバーロードは 1 つの関数です。`state` を渡すとその状態を使い、
個別の設定引数は使いません。`content` の中の `marker` / `markers` はグループへ、
それ以外（ポリラインなど）は地図へ入ります。

## 寿命

Compose の `remember` / `LaunchedEffect` / `DisposableEffect` は、
`flatter_sdk_core` の `MapContentContribution` / `MapContentEffect` /
`MapContentHost` が受け持ちます。グループは「content の中で何番目の
`markerClusterGroup` か」（または `key`）で再ビルドをまたいで同じものとして扱われ、
content から消えるか地図が破棄されると、コントローラ・層・マーカーを地図から外します。

## 単位

`clusterRadiusPx` はタイル座標（256 = 1 タイル）の px、`spiderfyMarkerSizePx` /
`spiderfyMarkerMarginPx` は dp（Flutter の論理 px、iOS の point と同じ単位）です。android-marker-clustering も dp として扱います（MapConductor/android-marker-clustering#23）。
端末の密度は掛けません。
