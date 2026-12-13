import 'dart:io';

/// Compare the paired SDK checkouts without depending on Flutter or Gradle.
void main(List<String> args) {
  final root = File.fromUri(Platform.script).parent.parent;
  final android = Directory('${root.parent.path}/android-sdk');
  final src = Directory(
    '${android.path}/android-for-maplibre/src/main/java/com/mapconductor/maplibre',
  );
  final dart = Directory('${root.path}/flatter-for-maplibre/lib/src');
  int count = 0, fixtures = 0;
  void fail(String reason) {
    stderr.writeln(reason);
    exitCode = 1;
  }

  if (!src.existsSync()) throw StateError('Missing ${src.path}');
  final library = File('${dart.path}/maplibre_shape_overlay_renderer.dart')
      .readAsStringSync();
  for (final kind in ['circle', 'polygon', 'polyline']) {
    final dir = Directory('${src.path}/$kind');
    final expected = <String>{};
    for (final file in dir.listSync().whereType<File>().where(
      (f) => f.path.endsWith('.kt'),
    )) {
      final name = file.uri.pathSegments.last.split('.').first;
      final filename =
          name
              .replaceAllMapped(
                RegExp('[a-z0-9][A-Z]'),
                (m) => '${m[0]![0]}_${m[0]![1]}',
              )
              .toLowerCase()
              .replaceFirst('map_libre_', 'maplibre_') +
          '.dart';
      expected.add(filename);
      final target = File('${dart.path}/$kind/$filename');
      if (!target.existsSync() ||
          !target.readAsStringSync().contains(RegExp('class $name\\s')) ||
          !library.contains("part '$kind/$filename';")) {
        fail('Check $kind/$name.kt -> $kind/$filename');
      } else {
        count++;
      }
    }
    for (final file in Directory(
      '${dart.path}/$kind',
    ).listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (name.endsWith('.dart') && !expected.contains(name))
        fail('No Android counterpart for $kind/$name');
    }
  }
  final resources = Directory('${root.path}/flatter-sdk-core/test/resources');
  for (final name in [
    'polygon-hole-union-fixture.txt',
    'geocell-expected.txt',
    'projection-expected.txt',
    'zoom-golden.txt',
  ]) {
    final source = File(
      '${android.path}/android-sdk-core/src/test/resources/$name',
    );
    final target = File('${resources.path}/$name');
    if (!source.existsSync()) {
      fail('Missing Android resource $name');
      continue;
    }
    if (args.contains('--sync-fixtures')) source.copySync(target.path);
    if (!target.existsSync() ||
        target.readAsStringSync() != source.readAsStringSync()) {
      fail('Different test resource: $name');
    } else {
      fixtures++;
    }
  }
  stdout.writeln('Matched $count classes and $fixtures test resources.');
}
