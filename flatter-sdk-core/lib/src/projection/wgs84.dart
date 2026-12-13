import 'dart:math' as math;
import '../features/geo_point.dart';
import 'projected_point.dart';
import 'projection_interface.dart';

/*
 * Copyright 2013 Google Inc.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 * port from here
 * https://github.com/googlemaps/android-maps-utils/blob/70a77b066b8391da06a2d708792de8337bf5d3b6/library/src/main/java/com/google/maps/android/projection/SphericalMercatorProjection.java
 */
const WGS84 = Wgs84WorldPixelProjection._();

/// The 256-pixel Mercator world used by the Kotlin SDK's WGS84 object.
class Wgs84WorldPixelProjection implements ProjectionInterface {
  const Wgs84WorldPixelProjection._();

  @override
  ProjectedPoint project(GeoPointInterface position) {
    final sinLatitude = math.sin(position.latitude * math.pi / 180);
    return ProjectedPoint(
      (position.longitude / 360 + 0.5) * 256,
      (0.5 - math.log((1 + sinLatitude) / (1 - sinLatitude)) / (4 * math.pi)) *
          256,
    );
  }

  @override
  GeoPointInterface unproject(ProjectedPoint point) => _UnprojectedPoint(
        90 -
            math.atan(math.exp((point.y / 256 - 0.5) * 2 * math.pi)) *
                360 /
                math.pi,
        (point.x / 256 - 0.5) * 360,
      );
}

class _UnprojectedPoint implements GeoPointInterface {
  const _UnprojectedPoint(this.latitude, this.longitude);

  @override
  final double latitude;
  @override
  final double longitude;
  @override
  double? get altitude => null;

  @override
  GeoPointInterface wrap() => GeoPoint.from(this).wrap();
}
