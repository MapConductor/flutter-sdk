/// What the examples need from the host beyond the SDK: HTTP, a small file
/// store, a local endpoint for tiles/glyphs/sprites, and a header echo.
///
/// Android/iOS use `dart:io` (HttpClient, the temp directory, a loopback
/// HttpServer), exactly as before. Flutter web uses browser `fetch`, an
/// in-memory store and the SDK's `LocalTileServer` file routes, which
/// maplibre-gl-js reaches through the `mc-local-tile://` protocol.
library;

export 'platform_common.dart';
export 'platform_io.dart' if (dart.library.js_interop) 'platform_web.dart';
