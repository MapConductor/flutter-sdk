import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final parse = AbstractDefaultIcon.parseLabelPosition;
  test('default is center center', () {
    expect(parse(AbstractDefaultIcon.DEFAULT_LABEL_POSITION), (0, 0));
    expect(AbstractDefaultIcon.DEFAULT_LABEL_WRITING_MODE, 'horizontal-tb');
  });
  test('reads both axes', () {
    expect(parse('right center'), (1, 0));
    expect(parse('left top'), (-1, -1));
    expect(parse('center bottom'), (0, 1));
  });
  test(
    'keyword order does not matter',
    () => expect(parse('right top'), parse('top right')),
  );
  test('single keyword leaves other axis centered', () {
    expect(parse('right'), (1, 0));
    expect(parse('top'), (0, -1));
  });
  test('unknown words fall back to center', () {
    expect(parse('  middle  '), (0, 0));
    expect(parse(' RIGHT   Bottom '), (1, 1));
  });
}
