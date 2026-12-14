import 'dart:io';
import 'dart:typed_data';

const bool setsUserAgent = true;

final _client = HttpClient()..connectionTimeout = const Duration(seconds: 15);

Future<Uint8List?> fetchTile(String url, Map<String, String> headers) async {
  try {
    final request = await _client.getUrl(Uri.parse(url));
    headers.forEach(request.headers.set);
    final response = await request.close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.drain<void>();
      return null;
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  } catch (_) {
    return null;
  }
}
