import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final parse = IconLabelLayout.parseLabelPosition;
  test('defaultIsCenterCenter',
      () => expect(parse(IconLabelLayout.defaultLabelPosition), (0, 0)));
  test('readsBothAxes', () {
    expect(parse('right center'), (1, 0));
    expect(parse('left top'), (-1, -1));
    expect(parse('center bottom'), (0, 1));
  });
  test('keywordOrderDoesNotMatter',
      () => expect(parse('right top'), parse('top right')));
  test('singleKeywordLeavesOtherAxisCentered', () {
    expect(parse('right'), (1, 0));
    expect(parse('top'), (0, -1));
  });
  test('unknownWordsFallBackToCenter', () {
    expect(parse('  middle  '), (0, 0));
    expect(parse(' RIGHT   Bottom '), (1, 1));
  });
  for (final x in ['left', 'center', 'right']) {
    for (final y in ['top', 'center', 'bottom']) {
      test('pin and bubble anchors for $x $y', () {
        final layout = IconLabelLayout.compute(
            markerSize: 48,
            bodyLeft: 9,
            bodyRight: 39,
            bodyTop: 1,
            bodyBottom: 46,
            centerY: 16.8,
            sideCenterY: 23.5,
            label: const LabelMetrics(width: 76, height: 22, contentWidth: 72),
            outlinePx: 2,
            labelPosition: '$x $y');
        final a = layout.toBitmapFraction(const Offset(.5, 1));
        final b = layout.toBitmapFraction(const Offset(.5, 0));
        expect(a.dx, b.dx);
        expect((a.dy - b.dy) * layout.bitmapHeight, closeTo(48, 1e-8));
        expect(layout.labelCenterX - layout.markerOffsetX,
            closeTo({'left': -31.4, 'center': 24, 'right': 79.4}[x]!, 1e-8));
        expect(
            layout.labelCenterY - layout.markerOffsetY,
            closeTo(
                (x == 'center'
                    ? [-12.4, 16.8, 59.4]
                    : [12, 23.5, 35])[parse(y).$2 + 1],
                1e-8));
      });
    }
  }
}
