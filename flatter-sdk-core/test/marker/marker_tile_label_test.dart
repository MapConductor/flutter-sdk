import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Run = (String, bool);
typedef _Output = List<(_Run, double, double)>;

class _Typesetter extends LabelTypesetterBase<_Output, _Run> {
  _Typesetter({required super.vertical})
      : super(text: 'AB', textSizePx: 12, outlinePx: 2);
  int disposed = 0;
  @override
  Iterable<String> get glyphs => vertical ? text.split('') : [text];
  @override
  _Run createPainter(String glyph, bool outline) => (glyph, outline);
  @override
  double widthOf(_Run painter) => painter.$1.length * 5.0;
  @override
  double heightOf(_Run painter) => 8;
  @override
  void paint(_Run p, _Output canvas, double x, double y) =>
      canvas.add((p, x, y));
  @override
  void disposePainter(_Run p) {
    disposed++;
  }
}

void main() {
  test('vertical labels use one em per glyph and paint outlines first', () {
    final t = _Typesetter(vertical: true);
    final metrics = t.measure();
    expect((metrics.width, metrics.height, metrics.contentWidth), (16, 28, 12));
    final _Output out = [];
    t.draw(out, 10.2, 14.7, alignToPixel: true);
    expect(out, [
      (('A', true), 7.5, 5.0),
      (('A', false), 7.5, 5.0),
      (('B', true), 7.5, 17.0),
      (('B', false), 7.5, 17.0)
    ]);
    expect(t.disposed, 6);
  });
  test('horizontal labels use a single centered run', () {
    final t = _Typesetter(vertical: false);
    final metrics = t.measure();
    expect((metrics.width, metrics.height, metrics.contentWidth), (14, 12, 10));
    final _Output out = [];
    t.draw(out, 20, 10);
    expect(out, [(('AB', true), 15.0, 6.0), (('AB', false), 15.0, 6.0)]);
    expect(t.disposed, 3);
  });
}
