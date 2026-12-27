import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


// 上方選單列（照 Dart 給的內容建）

/// 上方選單列：Dart 送來已經翻譯好的整份選單，這裡照著建。
/// 系統本來就有的動作（拷貝、貼上、最小化…）用 role 交給系統；其他的點了送回 Dart（id）。
final class AppMenu: NSObject, NSMenuItemValidation {
  static let shared = AppMenu()
  var send: ((String) -> Void)?
  private var lastSpec = ""
  private var disabled = Set<String>()

  private static let roles: [String: Selector] = [
    "about": #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
    "hide": #selector(NSApplication.hide(_:)),
    "hideOthers": #selector(NSApplication.hideOtherApplications(_:)),
    "showAll": #selector(NSApplication.unhideAllApplications(_:)),
    "terminate": #selector(NSApplication.terminate(_:)),
    "undo": Selector(("undo:")),
    "redo": Selector(("redo:")),
    "cut": #selector(NSText.cut(_:)),
    "copy": #selector(NSText.copy(_:)),
    "paste": #selector(NSText.paste(_:)),
    "selectAll": #selector(NSText.selectAll(_:)),
    "minimize": #selector(NSWindow.performMiniaturize(_:)),
    "zoom": #selector(NSWindow.performZoom(_:)),
    "close": #selector(NSWindow.performClose(_:)),
    "front": #selector(NSApplication.arrangeInFront(_:)),
    "fullscreen": #selector(NSWindow.toggleFullScreen(_:)),
    "sidebar": #selector(NSSplitViewController.toggleSidebar(_:)),
  ]

  func build(_ spec: [[String: Any]]) {
    let key = "\(spec)"
    if key == lastSpec { return }
    lastSpec = key
    disabled = []
    let bar = NSMenu()
    var windowsMenu: NSMenu?
    var helpMenu: NSMenu?
    for m in spec {
      let title = m["title"] as? String ?? ""
      let top = NSMenuItem(title: title, action: nil, keyEquivalent: "")
      let menu = NSMenu(title: title)
      for it in m["items"] as? [[String: Any]] ?? [] {
        if it["sep"] as? Bool == true {
          menu.addItem(.separator())
          continue
        }
        let id = it["id"] as? String ?? ""
        let k = it["key"] as? String ?? ""
        let item = NSMenuItem(title: it["title"] as? String ?? "", action: nil, keyEquivalent: k)
        var mods: NSEvent.ModifierFlags = []
        for x in it["mods"] as? [String] ?? ["cmd"] {
          switch x {
          case "cmd": mods.insert(.command)
          case "shift": mods.insert(.shift)
          case "opt": mods.insert(.option)
          case "ctrl": mods.insert(.control)
          default: break
          }
        }
        item.keyEquivalentModifierMask = k.isEmpty ? [] : mods
        if let r = it["role"] as? String, let sel = Self.roles[r] {
          item.action = sel // 交給目前的視窗或輸入框
        } else {
          item.action = #selector(picked(_:))
          item.target = self
          item.representedObject = id
          if it["enabled"] as? Bool == false { disabled.insert(id) }
        }
        if it["on"] as? Bool == true { item.state = .on }
        menu.addItem(item)
      }
      top.submenu = menu
      bar.addItem(top)
      switch m["role"] as? String {
      case "window": windowsMenu = menu
      case "help": helpMenu = menu
      default: break
      }
    }
    NSApp.mainMenu = bar
    if let w = windowsMenu { NSApp.windowsMenu = w }
    if let h = helpMenu { NSApp.helpMenu = h }
  }

  @objc private func picked(_ it: NSMenuItem) {
    if let id = it.representedObject as? String { send?(id) }
  }

  func validateMenuItem(_ it: NSMenuItem) -> Bool {
    guard it.action == #selector(picked(_:)), let id = it.representedObject as? String else { return true }
    return !disabled.contains(id)
  }
}
