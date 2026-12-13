import 'package:flatter_sdk_core/src/shapetile/gl_shape_scene.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stroke pixel indices grow and reuse their backing storage', () {
    final visited = IntList(0);
    for (int i = 0; i < 513; i++) {
      visited.add(i * 2);
    }
    expect(visited.size, 513);
    expect(visited[512], 1024);
    final buffer = visited.data;
    visited.clear();
    expect(visited.size, 0);
    visited.add(123);
    expect(visited.data, same(buffer));
    expect(visited[0], 123);
  });
}
