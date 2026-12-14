import "package:analyzer/dart/analysis/features.dart";

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

typedef Param = ({
  String name,
  String type,
  String value,
  bool named,
  bool optional,
});
typedef Method = ({
  String path,
  int line,
  String owner,
  String name,
  String signature,
  String result,
  List<Param> params,
  bool isStatic,
  bool private,
  String generics,
});
final dart = <Method>[];
final bases = <String, Set<String>>{};
String clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

class Collect extends RecursiveAstVisitor<void> {
  Collect(this.path, this.line);
  final String path;
  final int Function(int) line;
  @override
  void visitClassDeclaration(ClassDeclaration n) {
    bases.putIfAbsent(n.namePart.typeName.lexeme, () => {}).addAll({
      if (n.extendsClause != null)
        n.extendsClause!.superclass.toSource().split('<').first,
      for (final t in n.withClause?.mixinTypes ?? <NamedType>[])
        t.toSource().split('<').first,
    });
    super.visitClassDeclaration(n);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration n) {
    if (n.name == null) return;
    final parent = n.parent!.parent;
    if (parent is ClassDeclaration) {
      add(
        parent.namePart.typeName.lexeme,
        n.name!.lexeme,
        n.name!.offset,
        null,
        n.parameters,
        null,
        true,
        factory: n.factoryKeyword != null,
        constructor: true,
      );
    }
  }

  @override
  void visitMethodDeclaration(MethodDeclaration n) {
    if (n.isSetter || (n.parameters == null && n.name.lexeme != 'hashCode'))
      return;
    final owner = switch (n.parent!.parent) {
      ClassDeclaration c => c.namePart.typeName.lexeme,
      EnumDeclaration c => c.namePart.typeName.lexeme,
      MixinDeclaration c => c.name.lexeme,
      ExtensionDeclaration c => c.onClause!.extendedType.toSource(),
      ExtensionTypeDeclaration c => c.namePart.typeName.lexeme,
      _ => throw StateError(path),
    };
    add(
      owner,
      n.name.lexeme,
      n.name.offset,
      n.returnType,
      n.parameters,
      n.typeParameters,
      n.isStatic,
    );
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration n) {
    if (n.isSetter ||
        n.parent is! CompilationUnit ||
        n.functionExpression.parameters == null)
      return;
    add(
      '',
      n.name.lexeme,
      n.name.offset,
      n.returnType,
      n.functionExpression.parameters!,
      n.functionExpression.typeParameters,
      false,
    );
  }

  void add(
    String owner,
    String name,
    int offset,
    TypeAnnotation? type,
    FormalParameterList? list,
    TypeParameterList? generic,
    bool stat, {
    bool factory = false,
    bool constructor = false,
  }) {
    final result = factory
        ? 'factory $owner.'
        : constructor
        ? '$owner.'
        : type?.toSource() ?? '?';
    final g = generic?.toSource() ?? '';
    dart.add((
      path: path,
      line: line(offset),
      owner: owner,
      name: name,
      result: result,
      isStatic: stat,
      private: name.startsWith('_') || owner.startsWith('_'),
      generics: g,
      signature: clean(
        list == null
            ? '$result get $name'
            : constructor
            ? "$result$name${list.toSource()}"
            : "${stat ? 'static ' : ''}$result $name$g${list.toSource()}",
      ),
      params: [
        for (final p in list?.parameters ?? <FormalParameter>[])
          (
            name: p.name?.lexeme ?? '',
            type:
                (p.type?.toSource() ?? '?') +
                (p.functionTypedSuffix?.toSource() ?? ''),
            value: p.defaultClause?.value.toSource() ?? '',
            named: p.isNamed,
            optional: p.isOptional,
          ),
      ],
    ));
  }
}

List<String> files(String dir, String suffix) =>
    Directory(dir)
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .map((f) => f.path)
        .where((p) => p.endsWith(suffix))
        .toList()
      ..sort();

String norm(String s) {
  const types = {
    'Boolean': 'bool',
    'Int': 'int',
    'Long': 'int',
    'Short': 'int',
    'Byte': 'int',
    'Double': 'double',
    'Float': 'double',
    'Unit': 'void',
    'Any': 'Object',
    'ByteArray': 'Uint8List',
    // Primitive arrays and Dart typed or primitive lists are the same shape.
    'DoubleArray': 'Float64List',
    'FloatArray': 'Float32List',
    'IntArray': 'Int32List',
    'LongArray': 'Int64List',
    'MutableList': 'List',
    'MutableMap': 'Map',
    'MutableSet': 'Set',
    'MutableCollection': 'Collection',
    'CharSequence': 'String',
    // Compose units have no Dart type; the value is a logical pixel double.
    'Dp': 'double',
    'TextUnit': 'double',
  };
  var t = s.replaceAll(RegExp(r'\s+'), '');
  // Library prefixes (`ml.`, `ui.`) are imports, not types.
  t = t.replaceAll(RegExp(r'\b(?:ml|ui|math|dart\.ui)\.'), '');
  t = t.replaceAllMapped(RegExp(r'\b\w+\b'), (m) => types[m[0]] ?? m[0]!);
  t = t
      .replaceAll('List<double>', 'Float64List')
      .replaceAll('List<int>', 'Int32List');
  // Star projection is Dart's Object?.
  t = t.replaceAll(RegExp(r'(?<=[<,])\*(?=[,>])'), 'Object?');
  // Nested Kotlin types are flat names in Dart: OverlayStacking.Key.
  t = t.replaceAllMapped(
    RegExp(r'\b([A-Z]\w*)\.([A-Z]\w*)\b'),
    (m) => '${m[1]}${m[2]}',
  );
  t = _pairs(t);
  t = _functions(t);
  return t;
}

/// Pair<A,B> and Triple<A,B,C> are Dart records.
String _pairs(String t) {
  for (final name in ['Pair', 'Triple']) {
    while (true) {
      final i = t.indexOf('$name<');
      if (i < 0 || (i > 0 && RegExp(r'\w').hasMatch(t[i - 1]))) break;
      var depth = 0, j = i + name.length;
      for (; j < t.length; j++) {
        if (t[j] == '<') depth++;
        if (t[j] == '>' && --depth == 0) break;
      }
      t = '${t.substring(0, i)}(${t.substring(i + name.length + 1, j)})'
          '${t.substring(j + 1)}';
    }
  }
  return t;
}

/// Kotlin `(A)->R` and `suspend (A)->R` are Dart `R Function(A)` /
/// `Future<R> Function(A)`. Dart parameter names in function types are
/// dropped.
String _functions(String t) {
  t = t.replaceAllMapped(
    RegExp(r'(suspend)?\(([^()]*)\)->([\w<>?,.()]+?)(?=[,>)]|\?$|$)'),
    (m) => m[1] == null
        ? '${m[3]}Function(${m[2]})'
        : 'Future<${m[3]}>Function(${m[2]})',
  );
  return t.replaceAllMapped(
    RegExp(r'Function\(([^()]*)\)'),
    (m) =>
        'Function(${m[1]!.split(',').map((p) => p.replaceFirst(RegExp(r'(?<=[\w>?])[a-z]\w*$'), '')).join(',')})',
  );
}

/// Kotlin returns synchronously where Dart returns a Future: Flutter reaches
/// the native map through a platform channel, so these are a platform
/// constraint rather than a mismatch.
bool _asyncOnly(String kotlin, String dart) {
  final m = RegExp(r'^(?:Future|FutureOr)<(.*)>$').firstMatch(norm(dart));
  return m != null && m[1] == norm(kotlin);
}

Set<String> compare(List<String> k, Method d) {
  final p = d.params;
  final diff = <String>{};
  if ((k[4] == 'private') != d.private) diff.add('非公開');
  if ((k[5] == 'companion') != d.isStatic) diff.add('static');
  if (k[5] == 'object') diff.add('object');
  if (k[6] != '') diff.add('拡張');
  if (d.signature.contains(' get hashCode')) diff.add('getter');
  if (d.result.endsWith('.') && !d.result.startsWith('factory ')) {
    diff.add('名前付きコンストラクター');
  } else if (d.result.startsWith('factory ')) {
    diff.add('factory');
  } else if (k[7] == '?' || d.result == '?') {
    diff.add('戻り型推論');
  } else if (norm(k[7]) != norm(d.result)) {
    final suspend = RegExp(r'\bsuspend\b').hasMatch(k[9]);
    if (_asyncOnly(k[7], d.result)) {
      if (!suspend) diff.add('非同期');
    } else {
      diff.add('戻り型');
    }
  }
  if (norm(k[8]) != norm(d.generics)) diff.add('型引数');
  if (RegExp(r'\b(suspend|operator|infix|inline)\b').hasMatch(k[9]))
    diff.add('修飾子');
  if (k.length - 11 != 3 * p.length) diff.add('引数数');
  for (int i = 0; i < p.length && i * 3 + 13 < k.length; i++) {
    final j = 11 + 3 * i;
    if (p[i].named) diff.add('名前付き限定');
    if (p[i].name != k[j]) diff.add('引数名・順');
    if (norm(p[i].type) != norm(k[j + 1])) diff.add('引数型');
    if (p[i].optional != (k[j + 2] != '')) diff.add('必須性');
    if (p[i].value != k[j + 2]) diff.add('既定値');
  }
  return diff;
}

String code(String s) =>
    '`' + s.replaceAll('|', r'\|').replaceAll('`', 'ˋ') + '`';
String link(String path, int line, String owner) =>
    '[${owner.isEmpty ? "top" : owner} L$line]($path#L$line)';
String bare(String name) => name.replaceFirst(RegExp('^_'), '');
Set<String> ancestors(String owner) {
  final result = <String>{};
  final queue = [owner];
  while (queue.isNotEmpty) {
    for (final parent in bases[queue.removeLast()] ?? <String>{}) {
      if (result.add(parent)) queue.add(parent);
    }
  }
  return result;
}

void main(List<String> args) {
  final mapping = {
    for (final m in RegExp(
      r'\]\((\.\./android-sdk/[^)]+\.kt)\) \| \[.*?\]\((flatter-[^)]+\.dart)\)',
    ).allMatches(File('ANDROID_STRUCTURE.md').readAsStringSync()))
      m[1]!: m[2]!,
  };
  if (mapping.isEmpty) throw StateError('Missing file pairs');
  final modules =
      Directory('../android-sdk')
          .listSync()
          .whereType<Directory>()
          .where(
            (d) =>
                d.path.split('/').last.startsWith('android-') &&
                Directory('${d.path}/src/main').existsSync(),
          )
          .map((d) => d.path.split('/').last)
          .toList()
        ..sort();
  final paths = {
    for (final m in modules) m: files('../android-sdk/$m/src/main', '.kt'),
  };
  final kt = paths.values.expand((v) => v).toList();
  final libs =
      Platform.environment['KOTLIN_HOME'] ??
      '/Applications/Android Studio.app/Contents/plugins/Kotlin/kotlinc';
  final process = Process.runSync('java', [
    '-cp',
    '$libs/lib/*',
    'tool/methods/KotlinMethods.java',
    ...kt,
  ]);
  if (process.exitCode != 0) throw StateError(process.stderr);
  final rows = (process.stdout as String)
      .split('\n')
      .where((s) => s.isNotEmpty)
      .map((s) => s.split('\t'))
      .toList();
  final sources = [
    for (final p in [
      'flatter-sdk-core',
      'flatter-icons',
      'flatter-for-maplibre',
      'flatter-for-googlemaps',
      'flatter-marker-clustering',
    ])
      ...files('$p/lib', '.dart'),
  ];
  for (final f in sources) {
    final r = parseFile(
      path: File(f).absolute.path,
      featureSet: FeatureSet.latestLanguageVersion(),
    );
    r.unit.accept(Collect(f, (n) => r.lineInfo.getLocation(n).lineNumber));
  }
  final used = <Method>{};
  final summary = StringBuffer(),
      details = StringBuffer(),
      extra = StringBuffer();
  final publicGaps = StringBuffer();
  final contracts = StringBuffer();
  final contractCounts = <String, int>{};
  const fields = [
    '引数数',
    '引数名・順',
    '引数型',
    '必須性',
    '既定値',
    '名前付き限定',
    '型引数',
    '戻り型',
    '戻り型推論',
  ];
  int changedContracts = 0, suspendedResults = 0;

  final totals = List.filled(5, 0);
  final visibility = <String, List<int>>{};
  final overloads = <String, int>{};
  String keyOf(List<String> k) => [k[0], k[2], k[3], k[5]].join(':');
  for (final k in rows) {
    overloads.update(keyOf(k), (n) => n + 1, ifAbsent: () => 1);
  }
  final reasons = <String, int>{};
  for (final m in modules) {
    final stats = List.filled(5, 0);
    final group = rows.where((k) => k.first.split('/')[2] == m);
    details.writeln(
      '\n## $m\n\n| 宣言 | Kotlin | 判定・差分 | Dart 候補 |\n|---|---|---|---|',
    );
    for (final k in group) {
      if (k.length < 11 || (k.length - 11) % 3 != 0)
        throw FormatException(k.first);
      final path = mapping[k[0]];
      final owner = k[2], name = k[3];
      final sig = clean(
        '${k[9]} fun ${k[8]} ${k[6].isEmpty ? "" : k[6] + "."}$name${k[10]}: ${k[7]}',
      );
      final key = link(k.first, int.parse(k[1]), owner);
      final candidates = dart
          .where(
            (d) =>
                bare(d.name) == name ||
                (name == 'equals' && d.name == '==') ||
                (name == 'get' &&
                    d.name == '[]' &&
                    (k[9].contains('operator') ||
                        const {
                          'CircleTileFileStorage',
                          'MemoryShapeTileStorage',
                        }.contains(owner))),
          )
          .toList();
      final receiver = k[6].replaceFirst(RegExp(r'\.Companion$'), '');
      final receiverType = norm(receiver.split('<').first.replaceAll('?', ''));
      final simpleOwner = owner.split('.').last;
      final direct = candidates.where((d) {
        if (d.path != path) return false;
        if (receiverType.isNotEmpty) {
          final target = d.owner.split('<').first.replaceAll('?', '');
          if (target == receiverType ||
              (target == 'Iterable' && receiverType == 'List'))
            return true;
        }
        if (bare(d.owner) == owner) return true;
        if (owner.contains('.') &&
            (bare(d.owner) == simpleOwner ||
                bare(d.owner) == owner.replaceAll('.', '')))
          return true;
        if (owner == 'ShapeTileRenderer.Painter' &&
            d.owner == 'ShapeTilePainter')
          return true;
        const singletons = {
          'WGS84': 'Wgs84WorldPixelProjection',
          'WebMercator': 'WebMercatorProjection',
        };
        return singletons[owner] == d.owner;
      }).toList();
      final parents = ancestors(owner);
      final inherited = candidates
          .where(
            (d) =>
                owner.isNotEmpty &&
                parents.contains(d.owner) &&
                !d.isStatic &&
                !d.private,
          )
          .toList();
      final other = candidates
          .where((d) => owner.isNotEmpty && bare(d.owner) == owner)
          .toList();
      final options = path == null
          ? <Method>[]
          : direct.isNotEmpty
          ? direct
          : inherited.isNotEmpty
          ? inherited
          : other;
      final diffs = <String>{};
      if (options.isNotEmpty) {
        if (direct.isEmpty) diffs.add(inherited.isNotEmpty ? '継承候補' : '別ファイル');
        if (options.length > 1) diffs.add('複数候補');
        if (overloads[keyOf(k)]! > 1) diffs.add('多重定義');
        if (bare(options.first.name) != name ||
            bare(options.first.owner) != owner)
          diffs.add('所属・名前');
        diffs.addAll(compare(k, options.first));
        for (final flag in diffs) {
          reasons.update(flag, (v) => v + 1, ifAbsent: () => 1);
        }
      }
      used.addAll(options);
      final index = path == null
          ? 4
          : options.isEmpty
          ? 3
          : diffs.isNotEmpty
          ? 2
          : k[4] == 'private'
          ? 1
          : 0;
      stats[index]++;
      if (path != null)
        visibility.putIfAbsent(k[4], () => List.filled(4, 0))[index]++;
      final label = [
        '正規化一致',
        '非公開一致',
        diffs.join('・'),
        '同名候補なし',
        'ファイル対応外',
      ][index];
      if (index == 2 && k[4] == 'public') {
        final flags = fields.where(diffs.contains).toList();
        if (flags.isNotEmpty) {
          changedContracts++;
          for (final flag in flags) {
            contractCounts.update(flag, (v) => v + 1, ifAbsent: () => 1);
          }
          final candidate = options.first;
          final asyncResult =
              RegExp(r'\bsuspend\b').hasMatch(k[9]) &&
              k[7] != '?' &&
              norm(candidate.result) == 'Future<${norm(k[7])}>';
          if (asyncResult) suspendedResults++;
          final params = <String>[];
          for (
            int i = 0;
            i < candidate.params.length || 11 + i * 3 < k.length;
            i++
          ) {
            final offset = 11 + i * 3;
            final param = i < candidate.params.length
                ? candidate.params[i]
                : null;
            final left = offset < k.length;
            final optional = left && k[offset + 2].isNotEmpty;
            if (left &&
                param != null &&
                param.name == k[offset] &&
                norm(param.type) == norm(k[offset + 1]) &&
                param.value == k[offset + 2] &&
                param.optional == optional &&
                !param.named)
              continue;
            String describe(
              String name,
              String type,
              bool optional,
              String value,
              bool named,
            ) => code(
              '${named ? "named " : ""}$name: $type${optional ? " = ${value.isEmpty ? "省略可" : value}" : ""}',
            );
            final a = left
                ? describe(
                    k[offset],
                    k[offset + 1],
                    optional,
                    k[offset + 2],
                    false,
                  )
                : '—';
            final b = param == null
                ? '—'
                : describe(
                    param.name,
                    param.type,
                    param.optional,
                    param.value,
                    param.named,
                  );
            params.add('${i + 1}. $a → $b');
          }
          final result =
              '${code(k[7])} → ${code(candidate.result)}${asyncResult ? " (suspend → Future)" : ""}';
          contracts.writeln(
            '| $key ${code(k[3])} | ${flags.join("・")} | ${params.join("<br>")} | $result | ${link(candidate.path, candidate.line, candidate.owner)} |',
          );
        }
      }
      if (index == 3 && k[4] == 'public') {
        publicGaps.writeln(
          '| $m | ${k[0].split('/').last} | $key | ${code(sig)} | [Dart]($path) |',
        );
      }
      final matches = options
          .map((d) => '${link(d.path, d.line, d.owner)} ${code(d.signature)}')
          .join('<br>');
      details.writeln('| $key | ${code(sig)} | $label | $matches |');
    }
    for (int i = 0; i < 5; i++) {
      totals[i] += stats[i];
    }
    summary.writeln(
      '| [$m](#$m) | ${paths[m]!.length} | ${group.length} | ${stats.join(" | ")} |',
    );
  }
  for (final d in dart.where((d) => !used.contains(d))) {
    extra.writeln(
      '| ${link(d.path, d.line, d.owner)} | ${code(d.signature)} |',
    );
  }
  final report =
      '''# SDK メソッド照合

Android の android-* 各 src/main 配下 ${kt.length} Kotlin ファイルと Flutter 4パッケージの lib 配下 ${sources.length} Dart ファイルを構文解析。Kotlin ${rows.length} 宣言、Dart ${dart.length} 宣言。ファイル対応は [構造表](ANDROID_STRUCTURE.md) の ${mapping.length} 組。対応外は未実装を意味しません。

| Android | ファイル | 宣言 | 正規化一致 | 非公開一致 | 差分・要確認 | 同名候補なし | ファイル対応外 |
|---|---:|---:|---:|---:|---:|---:|---:|
${summary.toString().trimRight()}
| 合計 | ${kt.length} | ${rows.length} | ${totals.join(' | ')} |

## 対応ファイル内の Kotlin 宣言別集計

| 宣言の修飾子 | 合計 | 正規化一致 | 非公開一致 | 差分・要確認 | 同名候補なし |
|---|---:|---:|---:|---:|---:|
${visibility.entries.map((e) => '| ${e.key} | ${e.value.reduce((a, b) => a + b)} | ${e.value.join(" | ")} |').join('\n')}

## public 宣言の引数・戻り型

[引数別の差分](#引数別の差分) は $changedContracts 宣言です。候補なしは別集計です。各項目は重複します。戻り型の差のうち $suspendedResults 宣言は Kotlin の suspend 関数の結果型と Dart の Future の中身が基本型換算後に一致しています。差分件数には残しています。

| 比較項目 | 宣言数 |
|---|---:|
${fields.map((key) => '| $key | ${contractCounts[key] ?? 0} |').join('\n')}

## 判定基準

- 対象は型のメソッドとトップレベル関数。非公開、入れ子型、companion、拡張関数を含みます。Dart の名前付きコンストラクター、hashCode の getter、equals に対する ==、operator get に対する []、ShapeTileRenderer.Painter に対する ShapeTilePainter も比較候補に含めます。入れ子型は末尾名と連結名、拡張は受け手の基本型、WGS84 と WebMercator は定数の実装型も検索します。それ以外のコンストラクター、プロパティとアクセサー、ローカル関数、無名オブジェクト内の宣言、自動生成メソッドは除外します。
- 対応ファイル・型・名前で検索し、比較時に Dart の先頭の _ を除きます。継承と別ファイルは型の単純名による参考候補です。複数候補は先頭で比較します。オーバーロードは Kotlin 宣言ごとに数え、要確認とします。
- 正規化一致は引数名・順序・型・必須性・明示既定値、型引数、戻り型などの比較結果です。Int と Long は int、Float と Double は double、Unit は void、Any は Object、Boolean は bool、ByteArray は Uint8List に換算します。DoubleArray / IntArray などの基本型配列は Dart の型付きリストと基本型の List、Mutable の付くコレクションは付かないもの、Pair / Triple はレコード、`*` は Object?、入れ子の型 `A.B` は `AB`、関数型 `(A) -> R` は `R Function(A)`、Dp と TextUnit は double として比べ、`ml.` などのライブラリ接頭辞は除きます。suspend 関数の結果 T と Dart の Future<T> は一致とします。suspend でない Kotlin の結果 T を Dart が Future<T> / FutureOr<T> で返すものは「非同期」とし、戻り型の差とは分けます（Flutter はプラットフォームチャネル越しに地図へ触るため）。数値の精度や範囲は検証しません。
- Dart の名前付き引数は「名前付き限定」として区別します。公開範囲の厳密な一致、注釈、型解決、実装本体や実行結果は判定しません。非公開一致は双方 private の場合です。戻り型推論は要確認です。
- MarkerManager.lock / unlock は JVM ロック、finalize は GC 後処理です。Dart は isolate 内の同期更新と destroy() を使用します。

差分項目（重複あり） ${(reasons.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => '${e.key} ${e.value}').join('、')}。

## 個別に確認した差

- MathExt の Double.toFixed と Float.toFixed は小数桁数の既定値が 0 です。Dart の double 拡張とトップレベル関数でも既定値を 0 に統一しました。
- MarkerManager.registerEntity は両側とも entity のみを受け取ります。Dart では描画変更のない差し替えは rebindEntity が担当します。
- MarkerManager.defaultManager は Kotlin の companion 関数に対し Dart では名前付き factory です。索引への切り替え閾値の既定値は両側とも 2000 です。

## 再検査

flatter-sdk で `dart tool/check_android_methods.dart` を実行します。JDK と Android Studio の Kotlin コンパイラが必要です。別配置の場合は KOTLIN_HOME を指定します。analyzer は検査ツール専用です。差分の確認後、`--write` で更新します。検査成功は記録との一致を意味します。

## public 宣言で候補が見つからなかったもの

ここでの public は関数の宣言上の修飾子に基づきます。所属型の internal や SDK 内部向けの注釈によって実際の公開範囲は異なります。

| モジュール | ファイル | 型 | Kotlin | 対応ファイル |
|---|---|---|---|---|
$publicGaps

## 引数別の差分

Kotlin → Dart の順で、引数を宣言位置ごとに比較します。named は Dart の名前付き引数、? 単独は戻り型の推論を表します。オーバーロードや継承がある場合は本表の候補も参照してください。

| Kotlin | 差分 | 引数 | 戻り型 | Dart |
|---|---|---|---|---|
$contracts
$details
## 対応候補に採用されなかった Dart 宣言（${dart.length - used.length} 件）

| 宣言 | Dart |
|---|---|
$extra''';
  final out = File('ANDROID_METHODS.md');
  print(report.split('## 判定基準').first);
  if (args.contains('--write')) {
    out.writeAsStringSync(report);
  } else if (!out.existsSync() || out.readAsStringSync() != report) {
    stderr.writeln('ANDROID_METHODS.md と現在の宣言に差分があります。');
    exitCode = 1;
  }
}
