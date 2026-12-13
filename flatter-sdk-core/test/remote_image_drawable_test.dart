import 'dart:io';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('loaded images survive removal of the source and reuse the same bytes',
      () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file =
        await File('${dir.path}/a.png').writeAsBytes(transparentTilePng);
    final url = file.uri.toString();
    final first = RemoteImageDrawable(url);
    final id = first.identity();
    var completions = 0;
    expect(first.whenLoaded(() => completions++), isTrue);
    final bytes = await first.loaded;
    expect(bytes, transparentTilePng);
    expect(first.identity(), id + 1);
    expect(completions, 1);
    await file.delete();
    final next = RemoteImageDrawable(url);
    expect(next.isReady, isTrue);
    expect(next.whenLoaded(() => completions++), isFalse);
    expect(await next.loaded, same(bytes));
    expect(UrlImageDrawable(url, bytes), UrlImageDrawable(url, next.bitmap));
    expect(UrlImageDrawable(url, null), UrlImageDrawable(url, null));
  });
  test('failure settles once without changing identity', () async {
    final image = RemoteImageDrawable('unsupported://test');
    final id = image.identity();
    var calls = 0;
    expect(image.whenLoaded(() => calls++), isTrue);
    expect(await image.loaded, isNull);
    expect(image.whenLoaded(() => calls++), isFalse);
    expect(calls, 1);
    expect(image.identity(), id);
  });
}
