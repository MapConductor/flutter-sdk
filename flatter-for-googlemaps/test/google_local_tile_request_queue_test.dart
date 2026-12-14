import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flatter_for_googlemaps/src/raster/google_local_tile_request_queue.dart';
import 'package:flutter_test/flutter_test.dart';

// android-sdk の GoogleLocalTileRequestQueueTest をそのまま移したもの。
// Android は SDK のスレッドごとにブロックするが、Dart は非同期の待ちになる。
Future<void> _until(bool Function() condition) async {
  for (var i = 0; i < 1000 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 1));
  }
  expect(condition(), isTrue);
}

void main() {
  test(
    'obsolete pending requests return before the active render finishes',
    () async {
      final entered = Completer<void>();
      final release = Completer<void>();
      final queue = GoogleLocalTileRequestQueue((_, _) async {
        if (!entered.isCompleted) entered.complete();
        await release.future;
        return Uint8List.fromList([1]);
      }, width: 1);
      queue.updateZoom(12);
      final owner = queue.renderTile('owner', 12);
      var ownerDone = false;
      unawaited(owner.then((_) => ownerDone = true));
      await entered.future;
      final pending = queue.renderTile('pending', 12);
      queue.updateZoom(16);
      expect(await pending.timeout(const Duration(seconds: 1)), isNull);
      expect(ownerDone, isFalse);
      expect(queue.consumeRetryAfterZoom(), isTrue);
      expect(queue.consumeRetryAfterZoom(), isFalse);
      expect(await queue.renderTile('obsolete-arrival', 12), isNull);
      release.complete();
      expect(await owner.timeout(const Duration(seconds: 1)), isNull);
      queue.close();
    },
  );

  test(
    'current zoom preempts an adjacent fallback when every slot is occupied',
    () async {
      final entered = Completer<void>();
      final queue = GoogleLocalTileRequestQueue((url, cancelled) async {
        if (url == 'fallback') {
          entered.complete();
          while (!cancelled()) {
            await Future<void>.delayed(const Duration(milliseconds: 1));
          }
        }
        return Uint8List.fromList(utf8.encode(url));
      }, width: 1);
      queue.updateZoom(12);
      final fallback = queue.renderTile('fallback', 11);
      await entered.future;
      final current = queue.renderTile('current', 12);
      expect(
        utf8.decode((await current.timeout(const Duration(seconds: 1)))!),
        'current',
      );
      expect(await fallback.timeout(const Duration(seconds: 1)), isNull);
      queue.close();
    },
  );

  test(
    'concurrent SDK callbacks remain bounded and keep their coordinates',
    () async {
      var active = 0, peak = 0;
      final queue = GoogleLocalTileRequestQueue((url, _) async {
        active++;
        if (active > peak) peak = active;
        try {
          await Future<void>.delayed(const Duration(milliseconds: 2));
          return Uint8List.fromList(utf8.encode(url));
        } finally {
          active--;
        }
      }, width: 3);
      queue.updateZoom(12);
      final results = [
        for (var id = 0; id < 200; id++) queue.renderTile('12/$id/1612', 12),
      ];
      for (final (id, result) in results.indexed) {
        expect(
          utf8.decode((await result.timeout(const Duration(seconds: 5)))!),
          '12/$id/1612',
        );
      }
      expect(peak, inInclusiveRange(1, 3));
      expect(active, 0);
      queue.close();
    },
  );

  test(
    'removing the layer rejects new requests and cancels the active one',
    () async {
      var entered = false;
      final queue = GoogleLocalTileRequestQueue((_, cancelled) async {
        entered = true;
        while (!cancelled()) {
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
        return Uint8List.fromList([1]);
      });
      final running = queue.renderTile('active', 12);
      await _until(() => entered);
      queue.close();
      expect(await running.timeout(const Duration(seconds: 1)), isNull);
      expect(await queue.renderTile('after-close', 12), isNull);
      queue.close();
    },
  );
}
