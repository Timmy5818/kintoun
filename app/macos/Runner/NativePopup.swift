import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


/// 系統原生的下拉選單：Flutter 給選項、按鈕的位置，打勾的那項對齊按鈕（跟 NSPopUpButton 一樣）
final class NativePopup: NSObject {
  static let shared = NativePopup()
  private var result: FlutterResult?

  func show(_ a: [String: Any], in v: NSView, _ r: @escaping FlutterResult) {
    let m = NSMenu()
    m.autoenablesItems = false
    let checked = a["checked"] as? Int ?? -1
    let disabled = Set(a["disabled"] as? [Int] ?? [])
    let danger = Set(a["danger"] as? [Int] ?? [])
    for (i, t) in (a["items"] as? [String] ?? []).enumerated() {
      if t == "-" { m.addItem(.separator()); continue }
      let it = NSMenuItem(title: t, action: #selector(picked(_:)), keyEquivalent: "")
      it.target = self
      it.tag = i
      it.state = i == checked ? .on : .off
      it.isEnabled = !disabled.contains(i)
      if danger.contains(i) {
        it.attributedTitle = NSAttributedString(string: t, attributes: [.foregroundColor: NSColor.systemRed, .font: NSFont.menuFont(ofSize: 0)])
      }
      m.addItem(it)
    }
    m.minimumWidth = CGFloat((a["w"] as? NSNumber)?.doubleValue ?? 0)
    let x = CGFloat((a["x"] as? NSNumber)?.doubleValue ?? 0)
    let y = CGFloat((a["y"] as? NSNumber)?.doubleValue ?? 0)
    let h = CGFloat((a["h"] as? NSNumber)?.doubleValue ?? 0)
    let item = checked >= 0 ? m.items.first { $0.tag == checked && !$0.isSeparatorItem } : nil
    // 有打勾的：那一項蓋在按鈕上；沒有：從按鈕下緣打開
    let fy = item != nil ? y + h / 2 - 11 : y + h + 3
    let p = NSPoint(x: x - (item != nil ? 14 : 0), y: v.isFlipped ? fy : v.bounds.height - fy)
    result = r
    let ok = m.popUp(positioning: item, at: p, in: v)
    if !ok, let res = result { result = nil; res(-1) }
  }

  @objc private func picked(_ it: NSMenuItem) {
    result?(it.tag)
    result = nil
  }
}
