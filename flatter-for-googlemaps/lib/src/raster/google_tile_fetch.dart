import 'dart:typed_data';

import 'google_tile_fetch_stub.dart'
    if (dart.library.io) 'google_tile_fetch_io.dart'
    if (dart.library.js_interop) 'google_tile_fetch_web.dart'
    as platform;

/// Fetches one remote tile with [headers]: android-sdk's OkHttp call in
/// the tile provider. Null when the request fails or the server answers
/// anything but 2xx.
typedef GoogleTileFetch =
    Future<Uint8List?> Function(String url, Map<String, String> headers);

Future<Uint8List?> fetchGoogleTile(String url, Map<String, String> headers) =>
    platform.fetchTile(url, headers);

/// Whether the platform lets the app set `User-Agent` (browsers do not).
const bool googleTileFetchSetsUserAgent = platform.setsUserAgent;
