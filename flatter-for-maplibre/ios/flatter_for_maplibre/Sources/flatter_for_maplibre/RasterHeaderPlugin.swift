import Flutter
import Foundation
import MapLibre

public final class RasterHeaderPlugin: NSObject, FlutterPlugin {
    private let engine = UUID()

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "com.mapconductor/maplibre/rasterHeaders",
            binaryMessenger: registrar.messenger())
        let plugin = RasterHeaderPlugin()
        registrar.addMethodCallDelegate(plugin, channel: channel)
        registrar.publish(plugin)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard call.method == "replace" else {
            result(FlutterMethodNotImplemented)
            return
        }
        guard let args = call.arguments as? [String: Any],
              let owner = args["owner"] as? Int,
              let input = args["rules"] as? [[String: Any]] else {
            result(FlutterError(code: "INVALID_RULES", message: "Missing raster rules", details: nil))
            return
        }
        let rules = input.compactMap(Rule.init)
        guard rules.count == input.count else {
            result(FlutterError(code: "INVALID_HEADER", message: "Invalid raster headers", details: nil))
            return
        }
        HeaderInjector.shared.replace(engine: engine, owner: owner, rules: rules)
        result(nil)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        HeaderInjector.shared.replace(engine: engine, owner: nil, rules: [])
    }
}

private struct Rule {
    let host: String
    let port: Int?
    let headers: [String: String]

    init?(_ input: [String: Any]) {
        guard let host = input["host"] as? String,
              let headers = input["headers"] as? [String: String],
              headers.allSatisfy({ !$0.key.isEmpty &&
                  $0.key.rangeOfCharacter(from: .newlines) == nil &&
                  $0.value.rangeOfCharacter(from: .newlines) == nil }) else { return nil }
        self.host = host
        self.port = input["port"] as? Int
        self.headers = headers
    }
}

private final class HeaderInjector: NSObject, MLNNetworkConfigurationDelegate {
    static let shared = HeaderInjector()
    private let lock = NSLock()
    private var entries: [(engine: UUID, owner: Int, rules: [Rule])] = []
    private weak var previous: MLNNetworkConfigurationDelegate?

    func replace(engine: UUID, owner: Int?, rules: [Rule]) {
        lock.lock()
        entries.removeAll { $0.engine == engine && (owner == nil || $0.owner == owner) }
        if let owner, !rules.isEmpty { entries.append((engine, owner, rules)) }
        let empty = entries.isEmpty
        lock.unlock()
        let config = MLNNetworkConfiguration.sharedManager
        if empty {
            if config.delegate === self { config.delegate = previous }
        } else if config.delegate !== self {
            previous = config.delegate
            config.delegate = self
        }
    }

    @objc(willSendRequest:)
    func willSend(_ request: NSMutableURLRequest) -> NSMutableURLRequest {
        guard let url = request.url, let host = url.host?.lowercased() else { return request }
        lock.lock()
        let snapshot = entries
        lock.unlock()
        for entry in snapshot {
            if let rule = entry.rules.first(where: {
                $0.host == host && ($0.port == nil || $0.port == url.port)
            }) {
                for (name, value) in rule.headers {
                    request.setValue(value, forHTTPHeaderField: name)
                }
                break
            }
        }
        return request
    }
}
