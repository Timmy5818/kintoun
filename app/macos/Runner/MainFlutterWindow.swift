import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech

/// 設定視窗：標題列藏起來，紅黃綠按鈕移進浮起的側欄裡（跟 macOS 26 的系統設定一樣）。
/// 畫面要的大小、標題、拉動都由 Dart 透過 goku/win 呼叫。
class MainFlutterWindow: NSWindow {
  private var zoom: CGFloat = 1

  // 快速提問的視窗沒有邊框，預設不能打字；要自己說可以
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { true }

  private var chat: ChatWindowParts?

  override func awakeFromNib() {
    ImpellerSwitch.apply()
    NSWindow.allowsAutomaticWindowTabbing = false // 不要系統自己加的「顯示標籤頁列」
    // 聊天視窗：側欄、工具列用系統元件
    let ui = ProcessInfo.processInfo.environment["KINTOUN_UI"]
    if ui == "chat" || ui == "quick" {
      isRestorable = false // 每次都照程式決定的大小和位置打開（不要被系統套用上次另一個視窗的位置）
      chat = ChatWindowParts(window: self)
      startWinshot()
      super.awakeFromNib()
      return
    }
    let vc = FlutterViewController()
    contentViewController = vc
    titlebarAppearsTransparent = true
    titleVisibility = .hidden
    styleMask.insert(.fullSizeContentView)
    isMovableByWindowBackground = false
    setContentSize(NSSize(width: 980, height: 700))
    orderOut(nil) // 拿到資料再顯示，避免閃一下空白

    RegisterGeneratedPlugins(registry: vc)
    vc.registrar(forPlugin: "GokuSwitch").register(NativeSwitchFactory(messenger: vc.engine.binaryMessenger), withId: "goku/switch")
    let ch = FlutterMethodChannel(name: "goku/win", binaryMessenger: vc.engine.binaryMessenger)
    ch.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(nil) }
      let a = call.arguments as? [String: Any] ?? [:]
      func num(_ k: String) -> CGFloat { CGFloat((a[k] as? NSNumber)?.doubleValue ?? 0) }
      switch call.method {
      case "popup":
        return NativePopup.shared.show(a, in: vc.view, result)
      case "setup":
        self.title = a["title"] as? String ?? ""
        self.zoom = num("zoom")
        self.fit(num("w"), num("h"), num("minW"), num("minH"))
        self.center()
        self.front()
        self.placeLights()
      case "fit":
        self.zoom = num("zoom")
        self.fit(num("w"), num("h"), num("minW"), num("minH"))
        self.placeLights()
      case "title":
        self.title = a["title"] as? String ?? ""
      case "lights":
        // 開著小視窗（台詞、顯示時機…）時藏起主視窗的紅黃綠，不然會疊在小視窗上面
        let show = a["show"] as? Bool ?? true
        for k in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] { self.standardWindowButton(k)?.isHidden = !show }
      case "focus":
        self.front()
      case "appearance":
        let t = call.arguments as? String
        NSApp.appearance = t == "dark" ? NSAppearance(named: .darkAqua) : t == "light" ? NSAppearance(named: .aqua) : nil
        DispatchQueue.main.async { self.placeLights() } // 換深淺時系統會把紅黃綠放回原位，要再移一次
      case "fonts":
        return result(NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") })
      case "menu":
        AppMenu.shared.send = { id in ch.invokeMethod("menu", arguments: id) }
        AppMenu.shared.build(call.arguments as? [[String: Any]] ?? [])
      case "drag":
        if let e = NSApp.currentEvent { self.performDrag(with: e) }
      case "alert":
        // 系統的提示框（掛在設定視窗上）；回傳按了第幾個按鈕
        let al = NSAlert()
        al.messageText = a["title"] as? String ?? ""
        al.informativeText = a["info"] as? String ?? ""
        for b in a["buttons"] as? [String] ?? [] { al.addButton(withTitle: b) }
        al.beginSheetModal(for: self) { r in result(r.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue) }
        return
      default:
        return result(FlutterMethodNotImplemented)
      }
      result(nil)
    }
    for n in [NSWindow.didResizeNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
      NotificationCenter.default.addObserver(forName: n, object: self, queue: .main) { [weak self] _ in self?.placeLights() }
    }
    startWinshot()
    // 開發用：GOKU_PRESSTEST=1 時，5 秒後對畫面上第 2 個系統開關按住、拖過去拖回來再拖過去放開，順便每 40ms 存圖
    if let dir = ProcessInfo.processInfo.environment["GOKU_WINSHOT"], ProcessInfo.processInfo.environment["GOKU_PRESSTEST"] != nil {
      DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.pressTest(dir) }
    }
    super.awakeFromNib()
  }

  private func startWinshot() {
    // 開發用：GOKU_WINSHOT=資料夾 時每 2 秒把整個視窗（含系統開關）存成圖
    if let dir = ProcessInfo.processInfo.environment["GOKU_WINSHOT"] {
      var n = 0
      Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
        guard let self = self, self.isVisible,
              let f = dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage") else { return }
        typealias Cap = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        let cap = unsafeBitCast(f, to: Cap.self)
        if let img = cap(.null, 1 << 3, UInt32(self.windowNumber), 1 << 3 | 1 << 0)?.takeRetainedValue() {
          try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?
            .write(to: URL(fileURLWithPath: dir).appendingPathComponent(String(format: "w%02d.png", n)))
          n += 1
        }
      }
    }
  }

  private func pressTest(_ dir: String) {
    func all(_ v: NSView) -> [NSSwitch] { (v as? NSSwitch).map { [$0] } ?? v.subviews.flatMap(all) }
    let sws = all(contentView!.superview!).sorted { $0.convert($0.bounds, to: nil).maxY > $1.convert($1.bounds, to: nil).maxY }
    guard sws.count > 1 else { return }
    let s = sws[1]
    typealias Cap = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
    let cap = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage")!, to: Cap.self)
    let r = s.convert(s.bounds, to: nil)
    var n = 0
    func grab() {
      if let img = cap(.null, 1 << 3, UInt32(windowNumber), 1 << 3 | 1 << 0)?.takeRetainedValue(), let c = img.cropping(to: CGRect(x: r.minX - 20, y: frame.height - r.maxY - 12, width: r.width + 40, height: r.height + 24)) {
        try? NSBitmapImageRep(cgImage: c).representation(using: .png, properties: [:])?
          .write(to: URL(fileURLWithPath: dir).appendingPathComponent(String(format: "p%03d.png", n)))
      }
      n += 1
    }
    let on = s.state == .on
    let x0 = on ? r.maxX - 14 : r.minX + 12
    var xs: [CGFloat] = Array(repeating: x0, count: 6)
    let d: CGFloat = on ? -28 : 28
    for i in 1...10 { xs.append(x0 + d * CGFloat(i) / 10) }
    xs += Array(repeating: x0 + d, count: 5)
    for i in 1...10 { xs.append(x0 + d - d * CGFloat(i) / 10) }
    xs += Array(repeating: x0, count: 3)
    for i in 1...5 { xs.append(x0 + d * CGFloat(i) / 5) }
    xs += [-1] + Array(repeating: -2, count: 14)
    func ev(_ t: NSEvent.EventType, _ x: CGFloat) -> NSEvent {
      NSEvent.mouseEvent(with: t, location: NSPoint(x: x, y: r.midY), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: t == .leftMouseUp ? 0 : 1)!
    }
    var i = 0
    var last = x0
    let tm = Timer(timeInterval: 0.04, repeats: true) { [weak self] t in
      grab()
      if i >= xs.count { t.invalidate(); return }
      let x = xs[i]; i += 1
      if x == -1 { self?.postEvent(ev(.leftMouseUp, last), atStart: false) } else if x >= 0 { self?.postEvent(ev(.leftMouseDragged, x), atStart: false); last = x }
    }
    RunLoop.main.add(tm, forMode: .common)
    sendEvent(ev(.leftMouseDown, x0))
  }

  /// 不超過螢幕
  private func fit(_ w: CGFloat, _ h: CGFloat, _ minW: CGFloat, _ minH: CGFloat) {
    let room = (screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width: 1600, height: 1000)
    contentMinSize = NSSize(width: min(minW, room.width), height: min(minH, room.height))
    setContentSize(NSSize(width: min(w, room.width * 0.9), height: min(h, room.height * 0.85)))
  }

  private func front() {
    if isMiniaturized { deminiaturize(nil) }
    NSApp.activate(ignoringOtherApps: true)
    makeKeyAndOrderFront(nil)
  }

  /// 位置量自 macOS 26 的浮起側欄；系統改大小、切換視窗時會把按鈕放回原位，所以每次都要重放
  private func placeLights() {
    let left: CGFloat = 20, top: CGFloat = 22, step: CGFloat = 23
    let kinds: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
    for (i, k) in kinds.enumerated() {
      guard let b = standardWindowButton(k), let bar = b.superview?.superview else { return }
      var f = b.frame
      if i == 0 {
        var r = bar.frame
        r.size.height = f.size.height + top * zoom * 2
        r.origin.y = frame.size.height - r.size.height
        bar.frame = r
      }
      f.origin.x = left * zoom + step * CGFloat(i)
      f.origin.y = top * zoom
      b.setFrameOrigin(f.origin)
    }
  }
}
