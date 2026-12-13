import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Browser fetch. Subject to CORS like any page fetch: a server that sends no
/// `Access-Control-Allow-Origin` fails here and the image stays unloaded.
/// `file:` URLs cannot be read by a page.
Future<Uint8List?> fetchImage(Uri uri) async {
  if (uri.scheme != 'http' &&
      uri.scheme != 'https' &&
      uri.scheme != 'blob') {
    return null;
  }
  final response = await web.window.fetch(uri.toString().toJS).toDart;
  if (!response.ok) return null;
  final buffer = await response.arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}
