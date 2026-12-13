import 'package:flutter_test/flutter_test.dart';
import 'package:mapconductor_examples/main.dart';
import 'package:mapconductor_examples/sections.dart';
import 'package:mapconductor_examples/catalog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Android menu order and probe route', () {
    expect(
      sections.values.expand((e) => e),
      catalog.keys.where((e) => e != 'raster-header'),
    );
  });
  test('StoreMapPage original camera, data and navigation', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final camera = StoreMapPageViewModel.initCameraPosition;
    expect(camera.position.latitude, 21.382314);
    expect(camera.position.longitude, -157.933097);
    expect(camera.zoom, 10);
    final list = await starbucksHIList();
    expect(list, hasLength(25));
    final stores = list.map((m) => m.extra as StoreInfo);
    expect(stores.where((s) => s.driveThrough), hasLength(2));
    expect(stores.map((s) => s.store).toSet(), hasLength(4));
    final model = StoreMapPageViewModel();
    expect(
      model.onDirectionButtonClick(list.first),
      'google.navigation:q=59-720%20Kamehameha%20Highway%2C%20Haleiwa%2C%20HI%2096712',
    );
    model.onMarkerClick(list.first);
    expect(model.selectedMarker.value, list.first);
    model.onMapClick(tokyo);
    expect(model.selectedMarker.value, isNull);
    model.dispose();
  });
  testWidgets('original store labels and directions', (tester) async {
    final list = (await tester.runAsync(starbucksHIList))!;
    final store = list
        .map((m) => m.extra as StoreInfo)
        .firstWhere((s) => s.driveThrough);
    bool clicked = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StoreInfoView(info: store, onClick: () => clicked = true),
        ),
      ),
    );
    expect(find.text(store.address), findsOneWidget);
    expect(find.text('● Drive Through'), findsOneWidget);
    await tester.tap(find.text('Get Directions'));
    expect(clicked, isTrue);
  });
}
