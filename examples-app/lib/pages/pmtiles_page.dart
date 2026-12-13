part of '../main.dart';

extension PMTilesPage on DemoState {
  String get archiveName => alternate ? 'whitney' : 'florence';
  Future<void> extractPMTiles() async {
    final server = archives!, name = archiveName;
    final a = c.markers.getEntity('sw')!.state.position,
        b = c.markers.getEntity('ne')!.state.position;
    final box = sortedBounds(a, b);
    final keys = AreaPackage.keys(
      a,
      b,
      first: alternate ? 8 : 0,
      last: 15,
    ).take(20001).toList();
    if (keys.length > 20000) throw StateError('Select a smaller area');
    final tiles = <int, List<int>>{};
    for (final (i, key) in keys.indexed) {
      if (!mounted) return;
      final xyz = key.split('/').map(int.parse).toList();
      final data = await server.raw(name, xyz[0], xyz[1], xyz[2]);
      if (data != null) tiles[Archive.tileId(xyz[0], xyz[1], xyz[2])] = data;
      message('tiles ${i + 1}/${keys.length}');
    }
    final bytes = server.archives[name]!.subset(tiles, [
      box.southWest!.longitude,
      box.southWest!.latitude,
      box.northEast!.longitude,
      box.northEast!.latitude,
    ]);
    if (widget.local) {
      server.saved[name] = Archive(ByteData.sublistView(bytes));
    } else {
      if (name == 'florence') await server.saveFonts();
      final file = server.file(name);
      final temp = File('${file.path}.part');
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename(file.path);
      await server.load(name);
    }
    await cancelSelection();
    await pmtiles(move: false);
  }

  Widget archivePanel() {
    final server = archives;
    final saved = server?.saved[archiveName];
    final enabled = ready && !busy;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          children: [
            for (final (mode, label) in [
              (false, 'Vector (Florence)'),
              (true, 'Raster (Mt. Whitney)'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: alternate == mode,
                onSelected: enabled
                    ? (_) => run(() async {
                        if (selecting) await cancelSelection();
                        alternate = mode;
                        await pmtiles();
                      })
                    : null,
              ),
          ],
        ),
        Wrap(
          children: [
            if (selecting) ...[
              FilledButton(
                onPressed: enabled ? () => run(extractPMTiles) : null,
                child: Text(busy ? 'Downloading…' : 'Download'),
              ),
              TextButton(
                onPressed: enabled ? () => run(cancelSelection) : null,
                child: const Text('Cancel'),
              ),
            ] else ...[
              FilledButton(
                onPressed: enabled ? () => run(selectArea) : null,
                child: const Text('Select area…'),
              ),
              FilterChip(
                selected: offline,
                label: Text(offline ? '✈ Airplane mode ON' : '✈ Airplane mode'),
                onSelected: enabled
                    ? (value) => run(() async {
                        offline = value;
                        await pmtiles(move: false);
                      })
                    : null,
              ),
              OutlinedButton(
                onPressed: enabled && saved != null
                    ? () => run(() async {
                        server!.saved.remove(archiveName);
                        if (!widget.local)
                          await server.file(archiveName).delete();
                        if (!widget.local &&
                            !alternate &&
                            await server.fonts.exists())
                          await server.fonts.delete(recursive: true);
                        await pmtiles(move: false);
                      })
                    : null,
                child: const Text('Clear'),
              ),
            ],
          ],
        ),
        Text(
          alternate
              ? 'WebP tiles served as they are stored'
              : 'MVT drawn on the device from a pmtiles:// source',
        ),
        Text(
          error ??
              (busy
                  ? status
                  : selecting
                  ? 'drag SW/NE to choose the area, then Download'
                  : saved == null
                  ? 'nothing downloaded: Select area…, then Download'
                  : 'on device: ${saved.root.length} tiles, ${saved.data.lengthInBytes ~/ 1024} KB'),
        ),
      ],
    );
  }
}
