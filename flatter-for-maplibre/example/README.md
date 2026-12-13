# MapConductor MapLibre example

`flutter run -d DEVICE_ID` で MapLibre の地図と東京駅のマーカーを表示します。
外部タイルを使わない場合は `--dart-define=MAPCONDUCTOR_OFFLINE_DEMO=true` を渡します。

Android 実機の統合テストは `flutter test integration_test/maplibre_device_test.dart -d DEVICE_ID` で実行できます。
