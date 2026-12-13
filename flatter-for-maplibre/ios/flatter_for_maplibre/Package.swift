// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "flatter_for_maplibre",
    platforms: [.iOS("15.5")],
    products: [.library(name: "flatter-for-maplibre", targets: ["flatter_for_maplibre"])],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(url: "https://github.com/maplibre/maplibre-gl-native-distribution.git", exact: "7.0.0")
    ],
    targets: [
        .target(name: "flatter_for_maplibre", dependencies: [
            .product(name: "FlutterFramework", package: "FlutterFramework"),
            .product(name: "MapLibre", package: "maplibre-gl-native-distribution")
        ])
    ]
)
