import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


// 設定視窗裡的系統原生開關（給 Flutter 當成一個元件放進畫面）

/// 把系統真正的開關（NSSwitch）放進 Flutter 畫面裡，按住變玻璃、拖曳、果凍感都和系統一模一樣。
/// Dart 那邊用 AppKitView(viewType: "goku/switch")；每個開關有自己的 goku/switch/<id> 通道。
class NativeSwitchFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    NativeSwitchView(id: viewId, args: args as? [String: Any] ?? [:], messenger: messenger)
  }

  func createArgsCodec() -> (NSObjectProtocol & FlutterMessageCodec)? { FlutterStandardMessageCodec.sharedInstance() }
}

class NativeSwitchView: NSView {
  private let sw = NSSwitch()
  private let ch: FlutterMethodChannel

  init(id: Int64, args: [String: Any], messenger: FlutterBinaryMessenger) {
    ch = FlutterMethodChannel(name: "goku/switch/\(id)", binaryMessenger: messenger)
    super.init(frame: .zero)
    sw.controlSize = .small
    sw.focusRingType = .none
    sw.state = (args["on"] as? Bool ?? false) ? .on : .off
    sw.isEnabled = args["enabled"] as? Bool ?? true
    sw.target = self
    sw.action = #selector(flip)
    sw.translatesAutoresizingMaskIntoConstraints = false
    addSubview(sw)
    NSLayoutConstraint.activate([
      sw.centerXAnchor.constraint(equalTo: centerXAnchor),
      sw.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
    ch.setMethodCallHandler { [weak self] call, result in
      let a = call.arguments as? [String: Any] ?? [:]
      if call.method == "set", let self = self {
        let on: NSControl.StateValue = (a["on"] as? Bool ?? false) ? .on : .off
        if self.sw.state != on { self.sw.animator().state = on }
        self.sw.isEnabled = a["enabled"] as? Bool ?? true
      }
      result(nil)
    }
  }

  required init?(coder: NSCoder) { fatalError() }

  @objc private func flip() { ch.invokeMethod("flip", arguments: sw.state == .on) }

  deinit { ch.setMethodCallHandler(nil) }
}
