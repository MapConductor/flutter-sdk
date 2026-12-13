import 'package:flatter_icons/flatter_icons.dart';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Android custom icon anchors and drawable extents', () async {
    final circle = await CircleIcon.create(
      fillColor: const Color(0xff0000ff),
      strokeWidth: 2,
    );
    final flag = await FlagIcon.create(fillColor: const Color(0xff00ff00));
    final round = await RoundInfoBubbleIcon.create(label: r'$197');
    expect((circle.anchor.dx, circle.anchor.dy), (0, .5));
    expect((flag.anchor.dx, flag.anchor.dy), (.176, .91));
    expect((round.anchor.dx, round.anchor.dy), (.5, 1));
    expect(round.infoAnchor.dy, 1);
    expect(round.extentRatio.width, greaterThan(1));
    for (final icon in [circle, flag, round]) {
      final png = MarkerTileImage.decodePng(icon.toBitmapIcon().bitmap)!;
      expect(png.rgba, contains(255));
    }
  });

  test(
    'direct constructors and copies retain Android icon parameters',
    () async {
      final original = FlagIcon(scale: 2, iconSize: 32, debug: true);
      final clone = original.copy(scale: 1);
      final circle = CircleIcon(strokeWidth: 2);
      final round = RoundInfoBubbleIcon(label: '197');
      await Future.wait([
        original.ready,
        clone.ready,
        circle.ready,
        round.ready,
      ]);
      expect(clone.debug, isTrue);
      expect(original.scale, 2);
      expect(clone.iconSize, 32);
      expect(
        original.toBitmapIcon().size.width,
        2 * clone.toBitmapIcon().size.width,
      );
      expect(circle.anchor.dx, 0);
      expect(round.extentRatio.width, greaterThan(1));
    },
  );

  test('custom icons compare by their Android properties', () async {
    final a = await CircleIcon.create(strokeWidth: 2);
    final b = await CircleIcon.create(strokeWidth: 2);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(await CircleIcon.create(strokeWidth: 3)));
    expect(a.toString(), startsWith('CircleIcon('));
    final flag = await FlagIcon.create(debug: true);
    expect(flag.copy(scale: 2).debug, isTrue);
    final round = await RoundInfoBubbleIcon.create(label: 'x');
    final copied = round.copy(label: 'y', iconSize: round.iconSize);
    expect(copied.label, 'y');
    expect(copied, isNot(round));
    expect(round.copy(iconSize: round.iconSize), round);
  });
}
