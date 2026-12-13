import 'dart:io';
import 'dart:typed_data';

Future<Uint8List?> fetchImage(Uri uri) async {
  if (uri.scheme == 'file') return File.fromUri(uri).readAsBytes();
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(uri)).close();
    if (response.statusCode < 200 || response.statusCode >= 300) return null;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  } finally {
    client.close(force: true);
  }
}
