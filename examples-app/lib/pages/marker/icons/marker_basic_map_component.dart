part of '../../../main.dart';

extension MarkerBasicMapComponent on DemoState {
  Future<void> markerBasicMapComponent() async {
    final rows =
        jsonDecode(await rootBundle.loadString('assets/markers.json')) as List;
    for (final (i, row) in rows.indexed) {
      final icon = switch (i) {
        < 4 => DefaultMarkerIcon(
          label: ['0.7', '1.0', '1.4', '2.1'][i],
          scale: [.7, 1.0, 1.4, 2.1][i],
          debug: true,
        ),
        4 => DefaultMarkerIcon(),
        5 => DefaultMarkerIcon(
          fillColor: Color(0xffffff00),
          strokeColor: Colors.black,
          strokeWidth: 2,
        ),
        6 => DefaultMarkerIcon(
          fillColor: Color(0xff2ef527),
          strokeColor: const Color(0xfffc225c),
          label: 'AB',
          labelTextColor: Colors.white,
          labelStrokeColor: Colors.black,
        ),
        7 => DrawableDefaultIcon(asset: 'assets/human.webp'),
        8 => DrawableDefaultIcon(
          asset: 'assets/ic_launcher_foreground.webp',
          strokeColor: Colors.black,
          scale: 1.5,
        ),
        10 => await createMarkerWithLabelIcon(),
        _ => _sampleImage(i),
      };
      _addPin(GeoPoint.fromLatLong(row[0], row[1]), row[2], icon: icon);
    }
  }

  MarkerIconInterface _sampleImage(int i) {
    if (i == 9)
      return ImageIcon(
        asset: 'assets/wmo_00_clear.webp',
        anchor: const Offset(.5, 1),
        debug: true,
      );
    if (i == 11)
      return ImageIcon(
        asset: widget.local ? 'assets/cluster_red.png' : null,
        imageUrl: widget.local ? null : 'https://raw.githubusercontent.com/MapConductor/android-sdk/develop/example-app/src/main/assets/cluster_red.png',
        scale: .6,
        label: 'URL',
        labelPosition: 'bottom',
      );
    if (i == 12)
      return CircleIcon(fillColor: const Color(0xff0000ff), strokeWidth: 2);
    if (i == 13)
      return FlagIcon(
        fillColor: const Color(0xff00ff00),
        strokeColor: const Color(0xff888888),
      );
    if (i == 14) return RoundInfoBubbleIcon(label: r'$197');
    if (i == 15)
      return RightTailInfoBubbleIcon(
        label: '5時間37分',
        snippet: '304マイル',
        asset: 'assets/wmo_00_clear.webp',
        scale: .8,
      );
    throw RangeError.value(i);
  }

  Future<ImageIcon> createMarkerWithLabelIcon() async {
    final data = await rootBundle.load('assets/marker_with_label.webp');
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImage(image, ui.Offset.zero, ui.Paint());
    final label = TextPainter(
      text: const TextSpan(
        text: 'Label',
        style: TextStyle(color: Colors.white, fontSize: 40),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    label.paint(
      canvas,
      ui.Offset(
        77 - label.width / 2,
        120 - label.computeDistanceToActualBaseline(ui.TextBaseline.alphabetic),
      ),
    );
    label.dispose();
    final picture = recorder.endRecording();
    final composed = await picture.toImage(image.width, image.height);
    image.dispose();
    picture.dispose();
    final png = await composed.toByteData(format: ui.ImageByteFormat.png);
    composed.dispose();
    return ImageIcon(
      image: png!.buffer.asUint8List(),
      anchor: const Offset(.5, 1),
    );
  }
}
