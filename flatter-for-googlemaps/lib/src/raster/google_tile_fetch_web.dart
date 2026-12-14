import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const bool setsUserAgent = false;

Future<Uint8List?> fetchTile(String url, Map<String, String> headers) async {
  try {
    final init = web.Headers();
    headers.forEach((name, value) {
      // A page cannot set User-Agent; the browser drops or refuses it.
      if (name.toLowerCase() != 'user-agent') init.set(name, value);
    });
    final response = await web.window
        .fetch(url.toJS, web.RequestInit(headers: init))
        .toDart;
    if (!response.ok) return null;
    final buffer = await response.arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  } catch (_) {
    return null;
  }
}
