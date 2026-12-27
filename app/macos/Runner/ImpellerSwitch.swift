import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


// 畫圖引擎的切換（完整玻璃用 Impeller、霧面用 Skia），要在引擎建立前決定

/// 完整 Liquid Glass 要用 Impeller 畫（會折射）；霧面玻璃用 Skia（省記憶體）。
/// Flutter 只看 Info.plist 的 FLTEnableImpeller，所以在引擎建立前把讀這個值的地方換成看 KINTOUN_GLASS。
enum ImpellerSwitch {
  private static var done = false

  static func apply() {
    guard !done else { return }
    done = true
    guard let env = ProcessInfo.processInfo.environment["KINTOUN_GLASS"] else { return }
    want = env != "lite"
    let cls: AnyClass = Bundle.self
    guard let a = class_getInstanceMethod(cls, #selector(Bundle.object(forInfoDictionaryKey:))),
          let b = class_getInstanceMethod(cls, #selector(Bundle.kintoun_object(forInfoDictionaryKey:))) else { return }
    method_exchangeImplementations(a, b)
  }

  static var want = false
}

extension Bundle {
  @objc func kintoun_object(forInfoDictionaryKey key: String) -> Any? {
    if key == "FLTEnableImpeller" { return NSNumber(value: ImpellerSwitch.want) }
    return kintoun_object(forInfoDictionaryKey: key) // 交換過了，這裡其實是呼叫原本的
  }
}
