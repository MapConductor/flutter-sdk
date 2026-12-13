import 'dart:io';

Future<void> main(List<String> args) async {
  final root = File.fromUri(Platform.script).parent.parent;
  Future<bool> run(List<String> command, [String folder = '']) async {
    final process = await Process.start(
      Platform.resolvedExecutable,
      command,
      workingDirectory: '${root.path}/$folder',
      mode: ProcessStartMode.inheritStdio,
    );
    exitCode = await process.exitCode;
    return exitCode == 0;
  }

  if (!await run(['tool/check_android_sdk.dart'])) return;
  if (!File('${root.path}/tool/methods/.dart_tool/package_config.json')
          .existsSync() &&
      !await run(['pub', 'get'], 'tool/methods'))
    return;
  await run(['tool/methods/audit.dart', ...args]);
}
