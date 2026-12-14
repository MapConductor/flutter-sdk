import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Google Maps key from ios/Flutter/Secrets.xcconfig (gitignored) through
    // Info.plist's GMSApiKey. GMSServices is reached through the runtime: the
    // Maps SDK comes with the google_maps_flutter plugin's package, not as a
    // module of the Runner target.
    if let key = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String,
       !key.isEmpty,
       let services = NSClassFromString("GMSServices") as? NSObject.Type {
      _ = services.perform(NSSelectorFromString("provideAPIKey:"), with: key)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "StoreDirections")!
    FlutterMethodChannel(name: "com.mapconductor.examples/directions", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        let prefix = "google.navigation:q="
        guard call.method == "open", let uri = call.arguments as? String, uri.hasPrefix(prefix),
              let url = URL(string: "https://www.google.com/maps/dir/?api=1&destination=" + uri.dropFirst(prefix.count)) else {
          result(FlutterMethodNotImplemented)
          return
        }
        UIApplication.shared.open(url) { opened in
          if opened { result(nil) }
          else { result(FlutterError(code: "unavailable", message: "Cannot open directions", details: nil)) }
        }
      }
  }
}
