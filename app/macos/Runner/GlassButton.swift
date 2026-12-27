import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


// 聊天視窗用的系統玻璃按鈕（給 Flutter 當成一個元件）

/// Liquid Glass 的圓形按鈕（系統真正的 NSButton，macOS 26 的 .glass 樣式）。
/// Dart 用 AppKitView(viewType: "goku/glass")；每顆有自己的 goku/glass/<id> 通道：Dart 送 set、這邊送 tap。
class GlassButtonFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }
  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    GlassButtonView(id: viewId, args: args as? [String: Any] ?? [:], messenger: messenger)
  }
  func createArgsCodec() -> (NSObjectProtocol & FlutterMessageCodec)? { FlutterStandardMessageCodec.sharedInstance() }
}

class GlassButtonView: NSView {
  private let b = NSButton()
  private let ch: FlutterMethodChannel

  init(id: Int64, args: [String: Any], messenger: FlutterBinaryMessenger) {
    ch = FlutterMethodChannel(name: "goku/glass/\(id)", binaryMessenger: messenger)
    super.init(frame: .zero)
    b.title = ""
    b.imagePosition = .imageOnly
    if #available(macOS 26.0, *) {
      b.bezelStyle = .glass
      b.borderShape = .circle
    } else {
      b.bezelStyle = .circular
    }
    b.controlSize = .large
    b.focusRingType = .none
    b.target = self
    b.action = #selector(tap)
    b.translatesAutoresizingMaskIntoConstraints = false
    addSubview(b)
    NSLayoutConstraint.activate([
      b.centerXAnchor.constraint(equalTo: centerXAnchor),
      b.centerYAnchor.constraint(equalTo: centerYAnchor),
      b.widthAnchor.constraint(equalToConstant: 36),
      b.heightAnchor.constraint(equalToConstant: 36),
    ])
    apply(args)
    ch.setMethodCallHandler { [weak self] call, result in
      if call.method == "set" { self?.apply(call.arguments as? [String: Any] ?? [:]) }
      result(nil)
    }
  }

  required init?(coder: NSCoder) { fatalError() }

  private func apply(_ a: [String: Any]) {
    let sym = a["symbol"] as? String ?? "plus"
    let img = NSImage(systemSymbolName: sym, accessibilityDescription: a["tip"] as? String)
    b.image = img?.withSymbolConfiguration(.init(pointSize: 15, weight: .medium))
    b.toolTip = a["tip"] as? String
    // 送出鈕：藍色的玻璃
    if a["blue"] as? Bool == true {
      b.bezelColor = .controlAccentColor
      b.contentTintColor = .white
    } else {
      b.bezelColor = nil
      b.contentTintColor = .labelColor
    }
  }

  @objc private func tap() { ch.invokeMethod("tap", arguments: nil) }

  deinit { ch.setMethodCallHandler(nil) }
}
