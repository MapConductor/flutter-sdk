Pod::Spec.new do |s|
  s.name = 'flatter_for_maplibre'
  s.version = '0.1.0'
  s.summary = 'MapConductor MapLibre raster headers'
  s.homepage = 'https://mapconductor.com'
  s.license = { :file => '../LICENSE' }
  s.author = 'MapConductor'
  s.source = { :path => '.' }
  s.source_files = 'flatter_for_maplibre/Sources/flatter_for_maplibre/*.swift'
  s.dependency 'Flutter'
  s.dependency 'MapLibre', '7.0.0'
  s.swift_version = '5.0'
  s.ios.deployment_target = '15.5'
end
