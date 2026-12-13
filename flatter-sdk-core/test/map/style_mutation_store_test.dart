import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const roads =
      StyleMutation.SetPaint('roads', 'line-color', '"#fff"', '"#888"');
  const water =
      StyleMutation.SetPaint('water', 'fill-color', '"#000"', '"#a0c8f0"');
  const changedRoads =
      StyleMutation.SetPaint('roads', 'line-color', '"#f00"', '"#888"');
  late List<StyleMutation> applied;
  late StyleMutationStore store;

  setUp(() {
    applied = [];
    store = StyleMutationStore((mutations) {
      applied.addAll(mutations);
      return mutations
          .where((mutation) => mutation.propertyName == 'line-gradient')
          .toList();
    });
  });

  test('replacement restores dropped properties before applying new values',
      () {
    store.apply(const [roads, water]);
    applied.clear();
    store.apply(const [changedRoads]);
    expect(applied, [water.reversed(), changedRoads]);
    expect(store.applied, [changedRoads]);
  });

  test('clear restores properties and removes inserted layers', () {
    const layer = StyleMutation.AddLayer('bg', '{"id":"bg"}', 'roads');
    store.apply(const [roads, layer]);
    applied.clear();
    store.clear();
    expect(applied, [roads.reversed(), const StyleMutation.RemoveLayer('bg')]);
    expect(store.applied, isEmpty);
  });

  test('style load reapplies the whole set', () {
    store.apply(const [roads, water]);
    applied.clear();
    store.onStyleLoaded();
    expect(applied, [roads, water]);
  });

  test('style load with an empty set does nothing', () {
    store.onStyleLoaded();
    expect(applied, isEmpty);
  });

  test('unapplied mutations are forwarded to the caller', () {
    const gradient = StyleMutation.SetPaint(
        'roads', 'line-gradient', '["interpolate"]', 'null');
    expect(store.apply(const [roads, gradient]), [gradient]);
  });

  test('subsequent caller list changes cannot alter the installed set', () {
    final mutable = <StyleMutation>[roads];
    store.apply(mutable);
    mutable.clear();
    expect(store.applied, [roads]);
  });
}
