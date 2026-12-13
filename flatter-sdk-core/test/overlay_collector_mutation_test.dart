import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class Thing implements ComponentState {
  Thing(this.id, String label) {
    _label = mutations.notifying(label);
  }

  @override
  final String id;
  @override
  final mutations = StateMutationSignal();
  late final NotifyingState<String> _label;
  String get label => _label.value;
  set label(String value) => _label.value = value;
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late OverlayCollector<Thing> collector;
  late List<String> seen;

  setUp(() {
    collector =
        OverlayCollector(updateDebounce: const Duration(milliseconds: 5));
    seen = [];
    collector.setUpdateHandler((state) {
      seen.add('${state.id}=${state.label}');
    });
  });
  tearDown(() => collector.dispose());

  test('bulk removal detaches mutations and reinsertion reattaches', () async {
    final state = Thing('bulk', 'before');
    collector.flow.value = {state.id: state};
    state.label = 'visible';
    await settle();
    collector.flow.value = {};
    state.label = 'hidden';
    await settle();
    collector.flow.value = {state.id: state};
    state.label = 'restored';
    await settle();
    expect(seen, ['bulk=visible', 'bulk=restored']);
  });

  test('bulk publication preserves unrelated pending direct adds', () async {
    final pending = Thing('single', 'before');
    final bulk = Thing('bulk', 'before');
    await collector.add(pending);
    collector.flow.value = {bulk.id: bulk};
    pending.label = 'after';
    await settle();
    expect(seen, ['single=after']);
    expect(collector.flow.value.keys, unorderedEquals(['single', 'bulk']));
  });

  test('states retained across bulk changes keep reporting', () async {
    final states = List.generate(5, (i) => Thing('s$i', '0'));
    collector.flow.value = {for (final state in states) state.id: state};
    collector.flow.value = {
      for (final i in [0, 2, 4]) states[i].id: states[i]
    };
    for (final state in states) {
      state.label = '1';
    }
    await settle();
    expect(seen, ['s0=1', 's2=1', 's4=1']);
    seen.clear();
    collector.flow.value = {for (final state in states) state.id: state};
    for (final state in states) {
      state.label = '2';
    }
    await settle();
    expect(seen, [for (final state in states) '${state.id}=2']);
  });

  test('a list handover only reports its own states', () async {
    final states = List.generate(4, (i) => Thing('l$i', '0'));
    collector.flow.value = OverlayStateList(states);
    collector.flow.value = OverlayStateList(states.take(2).toList());
    for (final state in states) {
      state.label = '1';
    }
    await settle();
    expect(seen, ['l0=1', 'l1=1']);
  });

  test('state list follows its index after writing', () {
    final states = List.generate(3, (i) => Thing('w$i', '0'));
    final list = OverlayStateList(states);
    expect(list.states(), states);
    expect(list['w1'], same(states[1]));
    expect(list.get('w1'), same(states[1]));
    expect(list.containsKey('w1'), isTrue);
    expect(list.put('w1', Thing('w1', 'new')), same(states[1]));
    expect(list['w1']!.label, 'new');
    list.remove('w1');
    expect(list.containsKey('w1'), isFalse);
    expect(list.states(), [states[0], states[2]]);
    expect(list.keys, ['w0', 'w2']);
  });

  test('direct add reports a subsequent field write', () async {
    final state = Thing('a', 'before');
    await collector.add(state);
    await settle();
    state.label = 'after';
    await settle();
    expect(seen, ['a=after']);
  });

  test('reassigning an equal field value is ignored', () async {
    final state = Thing('a', 'same');
    await collector.add(state);
    state.label = 'same';
    await settle();
    expect(seen, isEmpty);
  });

  test('multiple writes in one sampling window deliver the latest value once',
      () async {
    final state = Thing('a', '0');
    await collector.add(state);
    state.label = '1';
    state.label = '2';
    state.label = '3';
    await settle();
    expect(seen, ['a=3']);
  });

  test('removed state stops reporting', () async {
    final state = Thing('a', 'before');
    await collector.add(state);
    await settle();
    collector.remove(state.id);
    state.label = 'after';
    await settle();
    expect(seen, isEmpty);
  });

  test('every state changed in a sampling window is delivered', () async {
    final a = Thing('a', '0');
    final b = Thing('b', '0');
    await collector.add(a);
    await collector.add(b);
    a.label = '1';
    b.label = '1';
    await settle();
    expect(seen, ['a=1', 'b=1']);
  });
}
