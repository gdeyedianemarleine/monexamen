import Flutter
import UIKit
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let summaryReader = SummaryReader()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let summary = FlutterMethodChannel(
        name: "ci.missionbepcbac/summary", binaryMessenger: controller.binaryMessenger)
      summary.setMethodCallHandler { [weak self] call, result in
        guard let reader = self?.summaryReader else {
          result(false)
          return
        }
        switch call.method {
        case "speak":
          reader.speak(call.arguments as? String, result: result)
        case "stop":
          reader.stop()
          result(true)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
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
    if ["https://monexamen.vercel.app/media/tir.mp4",
        "https://monexamen.vercel.app/media/tangente.mp4",
        "https://monexamen.vercel.app/media/proportion.mp4"].contains(raw) {
      return URL(string: raw)
    }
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

private final class SummaryReader: NSObject, AVSpeechSynthesizerDelegate {
  private let synthesizer = AVSpeechSynthesizer()
  private var current: AVSpeechUtterance?
  private var completion: FlutterResult?

  override init() {
    super.init()
    synthesizer.delegate = self
    NotificationCenter.default.addObserver(
      self, selector: #selector(onInactive(_:)), name: UIApplication.willResignActiveNotification, object: nil)
  }

  func speak(_ text: String?, result: @escaping FlutterResult) {
    stop()
    guard let text = text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          text.utf16.count <= 4000,
          let voice = AVSpeechSynthesisVoice.speechVoices().first(where: {
            $0.language.hasPrefix("fr-") && $0.identifier.hasPrefix("com.apple.")
          }) else {
      result(false)
      return
    }
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = voice
    current = utterance
    completion = result
    synthesizer.speak(utterance)
  }

  @objc private func onInactive(_ notification: Notification) { stop() }

  func stop() {
    guard current != nil else { return }
    current = nil
    let callback = completion
    completion = nil
    synthesizer.stopSpeaking(at: .immediate)
    callback?(true)
  }

  private func complete(_ utterance: AVSpeechUtterance, success: Bool) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.current === utterance else { return }
      self.current = nil
      let callback = self.completion
      self.completion = nil
      callback?(success)
    }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                         didFinish utterance: AVSpeechUtterance) {
    complete(utterance, success: true)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                         didCancel utterance: AVSpeechUtterance) {
    complete(utterance, success: false)
  }
}
