import 'dart:io';

final root = File.fromUri(Platform.script).parent.parent;
String normalize(String path) =>
    path.substring(0, path.lastIndexOf('.')).toLowerCase().replaceAll('_', '');

Map<String, String> index(String folder, String extension) {
  final dir = Directory('${root.path}/$folder');
  final files = <String, String>{};
  for (final file
      in dir.listSync(recursive: true, followLinks: false).whereType<File>()) {
    if (!file.path.endsWith(extension)) continue;
    final relative = file.path.substring(dir.path.length + 1);
    final key = normalize(relative);
    if (files.containsKey(key))
      throw StateError('Ambiguous path $relative in $folder');
    files[key] = relative;
  }
  if (files.isEmpty) throw StateError('Empty module $folder');
  return files;
}

// Deliberately limited to unindented, single-line declaration headers.
// Do not interpret a name match as signature or behavior equivalence.
final _kotlin = RegExp(
  r'^(?:(?:public|internal|open|abstract|sealed|data|value|fun|enum|annotation|final|external) +)*(?:class|interface|object|typealias) +([A-Za-z_]\w*)',
  multiLine: true,
);
final _singleton = RegExp(r'^(?:const|final) +([A-Z]\w*) *=', multiLine: true);
final _dart = RegExp(
  r'^(?:(?:abstract|base|final|interface|sealed|mixin) +)*(?:class|mixin|enum|typedef|extension type) +([A-Za-z_]\w*)',
  multiLine: true,
);
Iterable<String> declarations(String path, RegExp pattern) {
  final text = File('${root.path}/$path')
      .readAsStringSync()
      .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  return pattern.allMatches(text).map((m) => m[1]!);
}

void main(List<String> args) {
  const icons = 'flatter-icons/lib/src';
  const modules = {
    'android-sdk-core': ('core', 'flatter-sdk-core/lib/src'),
    'android-for-maplibre': ('maplibre', 'flatter-for-maplibre/lib/src'),
    'android-icons': ('icons', '$icons/icons'),
    'android-icons-jp': ('icons', 'flatter-icons/lib/src/icons'),
    'android-icons-us': ('icons', 'flatter-icons/lib/src/icons'),
    'android-icons-weather': ('icons', 'flatter-icons/lib/src/icons'),
  };
  const moved = {
    'BitmapIconCache.kt',
    'marker/AbstractDefaultIcon.kt',
    'marker/ColorDefaultIcon.kt',
    'marker/DrawableDefaultIcon.kt',
    'marker/ImageDefaultIcon.kt',
    'marker/ImageIcon.kt',
  };
  final locations = <String, List<String>>{};
  for (final package in [
    'flatter-sdk-core',
    'flatter-icons',
    'flatter-for-maplibre',
  ]) {
    final folder = '$package/lib/src';
    for (final path in index(folder, '.dart').values) {
      for (final name in declarations('$folder/$path', _dart)) {
        (locations[name] ??= []).add('$folder/$path');
      }
    }
  }
  final typeRows = StringBuffer();
  final differences = StringBuffer();
  final summary = StringBuffer('''# Android SDK ファイル対応表

`dart tool/check_android_sdk.dart` で差分を確認し、変更を確認した後に `--write` で再生成します。

対象は下記モジュールの Kotlin 本体です。拡張子、大文字小文字、アンダースコアを除いて相対パスを照合します。Core の描画依存ファイルは別配置です。Dart 独自ファイル、API、実装内容、動作の一致は検査対象外です。

| Android | 総数 | 同じ配置 | 別配置 | 対応なし |
| --- | ---: | ---: | ---: | ---: |''')..writeln();
  final details = StringBuffer();
  final marker = index('$icons/marker', '.dart');
  for (final entry in modules.entries) {
    final (package, dest) = entry.value;
    final src =
        '../android-sdk/${entry.key}/src/main/java/com/mapconductor/$package';
    final kt = index(src, '.kt'), dart = index(dest, '.dart');
    int singletons = 0, aligned = 0, elsewhere = 0, absent = 0;
    var same = 0, relocated = 0, missing = 0;
    details.writeln(
      '\n## ${entry.key}\n\n| Kotlin | Dart | 配置 | Kotlin の型名 |\n| --- | --- | --- | --- |',
    );
    for (final path in kt.values.toList()..sort()) {
      final leaf = path.split('/').last;
      final move = package == 'core' && moved.contains(path);
      final target = move ? marker[normalize(leaf)] : dart[normalize(path)];
      final folder = move ? '$icons/marker' : dest;
      final link = target == null
          ? '—'
          : '[`$folder/$target`]($folder/$target)';
      final values = target == null
          ? <String>{}
          : declarations('$folder/$target', _singleton).toSet();
      final names = declarations('$src/$path', _kotlin).toList()..sort();
      for (final name in names) {
        final found = locations[name] ?? [];
        if (found.contains('$folder/$target')) {
          aligned++;
        } else if (values.contains(name)) {
          singletons++;
          differences.writeln(
            '| [`$path`]($src/$path) | `$name` | 同名の値 $link |',
          );
        } else {
          if (found.isEmpty) {
            absent++;
          } else {
            elsewhere++;
          }
          final matches = (found..sort()).map((f) => '[`$f`]($f)').join('<br>');
          differences.writeln(
            '| [`$path`]($src/$path) | `$name` | ${matches.isEmpty ? '同名なし' : matches} |',
          );
        }
      }
      final String status;
      if (target == null) {
        missing++;
        status = '対応なし';
      } else if (move) {
        relocated++;
        status = '別配置';
      } else {
        same++;
        status = '同じ配置';
      }
      final typeList = names.map((name) => '`$name`').join(', ');
      details.writeln(
        '| [`$path`]($src/$path) | $link | $status | $typeList |',
      );
    }
    typeRows.writeln(
      '| ${entry.key} | $aligned | $singletons | $elsewhere | $absent |',
    );
    summary.writeln(
      '| ${entry.key} | ${kt.length} | $same | $relocated | $missing |',
    );
  }
  final report = File('${root.path}/ANDROID_STRUCTURE.md');
  summary.writeln('''

## 型名の照合

行頭から始まる単一行の型宣言を抽出します。Kotlin の private 宣言、入れ子の型、関数は対象外です。型別名を含みます。「同ファイルに同名の値」は Kotlin の object などを Dart の const または final で表現している候補です。同名の候補は SDK の3パッケージから検索します。型の用途や公開範囲は手動確認が必要です。

| Android | 対応ファイル内 | 同ファイルに同名の値 | 他ファイルに同名あり | 同名なし |
| --- | ---: | ---: | ---: | ---: |
$typeRows''');
  final content = '''$summary
### 型名または配置が異なる候補

| Kotlin | 型名 | Dart |
| --- | --- | --- |
$differences$details''';
  if (args.contains('--write')) {
    report.writeAsStringSync(content);
  } else if (!report.existsSync() || report.readAsStringSync() != content) {
    stderr.writeln('Android SDK の配置または型名が対応表と異なります。');
    final previous = report.existsSync()
        ? report.readAsLinesSync().toSet()
        : <String>{};
    final current = content.split('\n').toSet();
    for (final line in previous.difference(current)) {
      stderr.writeln('- $line');
    }
    for (final line in current.difference(previous)) {
      stderr.writeln('+ $line');
    }
    exitCode = 1;
  }
  stdout.write(summary);
}
