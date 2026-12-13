import 'package:flatter_icons/flatter_icons.dart';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('commonHospitalUsesStableIdentifier', () {
    expect(CommonMapIcons.hospital.id, 'hospital');
    expect(CommonMapIcons.hospital.viewBoxSize, 24);
  });
  test('rejectsInvalidIdentifier', () {
    expect(
      () => MapIconGlyph(id: 'Hospital Icon', pathData: 'M0 0 L1 1 Z'),
      throwsArgumentError,
    );
  });
  test('rejects empty glyphs and invalid view boxes', () {
    expect(
      () => MapIconGlyph(id: 'sample', pathData: '  '),
      throwsArgumentError,
    );
    expect(
      () => MapIconGlyph(id: 'sample', pathData: 'M0 0', viewBoxSize: 0),
      throwsArgumentError,
    );
  });
  test('each generated symbol renders inside the same pin', () async {
    final glyphs = [
      ...CommonMapIcons.values,
      ...JapanMapIcons.values,
      ...UnitedStatesMapIcons.values,
      ...WeatherMapIcons.values,
    ];
    expect(glyphs.map((g) => g.id).toSet(), hasLength(glyphs.length));
    final plain = await DefaultMarkerIcon(pixelRatio: 2).ready;
    for (final glyph in glyphs) {
      final icon = await PinGlyphIcon(glyph: glyph, pixelRatio: 2).ready;
      expect(icon.anchor, plain.anchor);
      expect(
        icon.toBitmapIcon().bitmap,
        isNot(equals(plain.toBitmapIcon().bitmap)),
        reason: glyph.id,
      );
    }
  });
  test(
    'hospital cross has its own cache identity and requested color',
    () async {
      final icon = PinGlyphIcon(glyph: CommonMapIcons.hospital, pixelRatio: 2);
      final blue = icon.copy(glyphColor: const Color(0xff0000ff));
      await Future.wait([icon.ready, blue.ready]);
      for (final item in [icon, blue]) {
        final png = MarkerTileImage.decodePng(item.toBitmapIcon().bitmap)!;
        final idx =
            ((png.height * .35).round() * png.width + png.width ~/ 2) * 4;
        expect(
          png.rgba.sublist(idx, idx + 4),
          item == icon ? [255, 255, 255, 255] : [0, 0, 255, 255],
        );
      }
    },
  );
}
