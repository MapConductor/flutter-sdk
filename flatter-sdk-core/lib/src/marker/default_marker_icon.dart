import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flatter_sdk_core/flatter_sdk_core.dart';

part 'color_default_icon.dart';
part 'drawable_default_icon.dart';
part 'image_default_icon.dart';
part 'image_icon.dart';
part 'abstract_default_icon.dart';
part 'bitmap_marker_icon.dart';

const _white = ui.Color(0xffffffff), _black = ui.Color(0xff000000);
const _center = Offset(.5, .5),
    _tip = Offset(.5, 1),
    _top = Offset(.5, 0);

const _omitted = Object();
