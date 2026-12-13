import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('delegated writes replay the current value and suppress equal updates',
      () async {
    final state = StateFlowDelegate<int?>(null);
    final flow = state.asStateFlow();
    final a = flow.stream.toList();
    state.setValue(1);
    state.value = 1;
    final b = flow.stream.toList();
    flow.value = 2;
    expect(state.getValue(), 2);
    await state.close();
    expect(await a, [null, 1, 2]);
    expect(await b, [1, 2]);
  });
}
