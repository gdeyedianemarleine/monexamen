import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let documents = FlutterMethodChannel(
        name: "ci.missionbepcbac/documents", binaryMessenger: controller.binaryMessenger)
      documents.setMethodCallHandler { call, result in
        guard call.method == "open" else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard let raw = call.arguments as? String, let url = AppDelegate.documentURL(raw) else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { opened in result(opened) }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  static func documentURL(_ raw: String) -> URL? {
    let hosts = ["dpfc-ci.net", "ecole-ci.org", "fomesoutra.com", "www.fomesoutra.com"]
    guard let parts = URLComponents(string: raw),
          parts.scheme == "https", let host = parts.host, hosts.contains(host),
          raw.hasPrefix("https://\(host)/"),
          parts.user == nil, parts.password == nil, parts.port == nil,
          parts.query == nil else { return nil }
    if let page = parts.percentEncodedFragment,
       page.range(of: "^page=[1-9][0-9]*$", options: .regularExpression) == nil {
      return nil
    }
    let path = parts.percentEncodedPath.lowercased()
    guard [".pdf", ".doc", ".docx", "/file"].contains(where: { path.hasSuffix($0) })
      else { return nil }
    return parts.url
  }
}
