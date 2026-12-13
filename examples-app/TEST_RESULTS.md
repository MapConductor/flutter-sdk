# MapLibre 実機テスト

各画面の自動テストが終了した時点の表示・状態を記録しました。画面によっては初期データとレイヤーの検証のみです。件数の違いには、画面寸法による表示範囲の違いが含まれます。背景地図にはオンラインスタイルを使用しました。

[実行コード](integration_test/catalog_test.dart) と [実装の相違点](README.md#android-版との相違点) も参照してください。画面ごとの「成功」は自動テストで検証した範囲を示します。

| 画面 ID | Pixel 5a | iPad Pro 11 インチ |
| --- | --- | --- |
| `map-basic` | 成功 · Hawaii · 25 stores · selection and dismissal | 成功 · Hawaii · 25 stores · selection and dismissal |
| `tilt-map` | 成功 · 48.8581, 2.2945 · z17.0 · 41° | 成功 · 48.8581, 2.2945 · z17.0 · 17° |
| `ui-settings` | 成功 · UI Settings | 成功 · UI Settings |
| `map-flyTo` | 成功 · Move Camera | 成功 · Move Camera |
| `map-fitBounds` | 成功 · Fit Bounds | 成功 · Fit Bounds |
| `map-design` | 成功 · OsmBrightEn | 成功 · OsmBrightEn |
| `map-visibleregion` | 成功 · SW 20.8600, -158.1412  NE 21.7534, -157.5762 | 成功 · SW 20.6620, -158.4310  NE 21.9490, -157.2856 |
| `map-projected` | 成功 · EPSG:3857   X 15558805   Y 4256848 m | 成功 · EPSG:3857   X 15558805   Y 4256848 m |
| `map-camerasync` | 成功 · Camera Sync | 成功 · Camera Sync |
| `camera-restriction` | 成功 · 35.6812, 139.7671 · z16.0 · 0° | 成功 · 35.6812, 139.7671 · z16.0 · 0° |
| `simple-info-bubble` | 成功 · Simple Text Bubble | 成功 · Simple Text Bubble |
| `styled-info-bubble` | 成功 · Custom Styled Bubble | 成功 · Custom Styled Bubble |
| `rich-content-info-bubble` | 成功 · Rich Content Bubble | 成功 · Rich Content Bubble |
| `multiple-info-bubbles` | 成功 · Multiple Bubbles | 成功 · Multiple Bubbles |
| `marker-basic` | 成功 · Marker | 成功 · Marker |
| `marker-label-position` | 成功 · Marker Label Position | 成功 · Marker Label Position |
| `marker-animation` | 成功 · Marker Animation | 成功 · Marker Animation |
| `marker-postoffice` | 成功 · 24526 features | 成功 · 24526 features |
| `marker-postoffice-cluster` | 成功 · 24526 features | 成功 · 24526 features |
| `marker-streettree` | 成功 · 133220 features | 成功 · 144183 features |
| `circle` | 成功 · Circle | 成功 · Circle |
| `antenna-horizons` | 成功 · 524231 · 500 m | 成功 · 524231 · 500 m |
| `groundImage` | 成功 · Ground Image | 成功 · Ground Image |
| `polyline` | 成功 · Polyline | 成功 · Polyline |
| `polyline-click` | 成功 | 成功 |
| `boston-roads` | 成功 · 12407 features | 成功 · 22382 features |
| `polygon` | 成功 · Polygon | 成功 · Polygon |
| `polygon-click` | 成功 · Outside | 成功 · Outside |
| `polygon-geodesic` | 成功 · Geodesic Polygons | 成功 · Geodesic Polygons |
| `polygon-hole` | 成功 · Map · 43.06500, 141.36000 | 成功 · Map · 43.06500, 141.36000 |
| `polygons` | 成功 · Polygons | 成功 · Polygons |
| `boston-buildings` | 成功 · 2827 features · Downtown | 成功 · 2827 features · Downtown |
| `rectangle` | 成功 · cell cell-0-0 on | 成功 · cell cell-0-0 on |
| `raster-layer` | 成功 · Raster Layer | 成功 · Raster Layer |
| `heatmap-overlay` | 成功 · 24526 features | 成功 · 24526 features |
| `vector-tile` | 成功 · 394 layers | 成功 · 394 layers |
| `vector-style` | 成功 · 273 layers | 成功 · 273 layers |
| `offline-map` | 成功 · downloading: 30 / 30 | 成功 · downloading: 30 / 30 |
| `pmtiles` | 成功 · USGS · Mt Whitney | 成功 · USGS · Mt Whitney |
| `geojson-basic` | 成功 · 1 features | 成功 · 1 features |
| `geojson-layer` | 成功 · 531 features | 成功 · 961 features |
| `kml-layer` | 成功 · 5 features | 成功 · 5 features |
| `gbif-japan` | 成功 · プロキシ未設定時の案内と集計指標の切り替え | 成功 · プロキシ未設定時の案内と集計指標の切り替え |
| `raster-header` | 成功 · X-Map-Test = maplibre-1 | 成功 · X-Map-Test = maplibre-1 |

Pixel 5a で再検証した画面は `map-projected`、`marker-postoffice`、`marker-postoffice-cluster`、`marker-streettree`、`pmtiles` です。

iPad Pro で再検証した画面は `pmtiles` です。
