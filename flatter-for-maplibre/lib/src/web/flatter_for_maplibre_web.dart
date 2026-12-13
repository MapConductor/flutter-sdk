import 'package:flutter_web_plugins/flutter_web_plugins.dart';

/// Web registrant of flatter_for_maplibre.
///
/// There is no method channel on the web: tiles and raster headers go through
/// maplibre-gl-js protocols registered when a map is created
/// (`ensureMapLibreWebProtocols`), since `maplibregl` only exists once
/// maplibre_gl's web plugin has loaded it. Declaring the platform lets a web
/// app depend on the package and keeps the native `RasterHeaderPlugin` out of
/// the web build.
class FlatterForMapLibreWeb {
  static void registerWith(Registrar registrar) {}
}
