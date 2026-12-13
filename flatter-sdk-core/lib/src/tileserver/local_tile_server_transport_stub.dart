import 'dart:typed_data';

typedef _Response = ({
  int status,
  Uint8List? bytes,
  String? contentType,
  String cacheControl
});

const String? inProcessScheme = null;

class LocalTileServerTransport {
  static Future<LocalTileServerTransport> bind() async =>
      throw UnsupportedError('Loopback HTTP requires Dart IO');

  bool get isRunning => false;
  String get baseUrl =>
      throw UnsupportedError('Loopback HTTP requires Dart IO');
  void listen(Future<_Response> Function(Uri, bool Function()) resolve) =>
      throw UnsupportedError('Loopback HTTP requires Dart IO');
  Future<void> close() async {}
}

Future<Uint8List?> readRouteFile(String root, List<String> relative) async =>
    null;

Future<_Response?> resolveInProcess(Uri uri, bool Function() isCancelled) =>
    Future.value(null);
