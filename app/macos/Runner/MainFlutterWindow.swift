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
      case "focus":
        self.front()
      case "fonts":
        return result(NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") })
      case "menu":
        AppMenu.shared.send = { id in ch.invokeMethod("menu", arguments: id) }
        AppMenu.shared.build(call.arguments as? [[String: Any]] ?? [])
      case "drag":
        if let e = NSApp.currentEvent { self.performDrag(with: e) }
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


// MARK: - 聊天視窗

/// 聊天視窗的系統元件：左邊側欄（搜尋＋對話清單）、上方工具列。右邊對話是 Flutter。
final class ChatWindowParts: NSObject, NSToolbarDelegate, AVSpeechSynthesizerDelegate {
  private weak var window: NSWindow?
  private let side = ChatSidebar()
  private lazy var dictation: Dictation = {
    let d = Dictation { [weak self] m in self?.ch.invokeMethod("dictation", arguments: m) }
    d.window = window
    return d
  }()
  private weak var sideItem: NSSplitViewItem?
  private var ch: FlutterMethodChannel!
  private weak var flutterVC: FlutterViewController?
  // 不能先拿 vc.view：Flutter 的畫面在放進視窗之前就載入的話，跟螢幕同步的計時接不上，每一格的時間都卡住（動畫不會動、還一直重畫）
  private var flutterView: NSView? { flutterVC?.view }

  init(window: NSWindow) {
    self.window = window
    super.init()
    let vc = FlutterViewController()
    RegisterGeneratedPlugins(registry: vc)
    vc.registrar(forPlugin: "GokuGlass").register(GlassButtonFactory(messenger: vc.engine.binaryMessenger), withId: "goku/glass")
    flutterVC = vc
    ch = FlutterMethodChannel(name: "goku/chat", binaryMessenger: vc.engine.binaryMessenger)
    side.send = { [weak self] m, a in self?.ch.invokeMethod(m, arguments: a) }
    ch.setMethodCallHandler { [weak self] call, result in
      if call.method == "sessions", let a = call.arguments as? [String: Any] {
        self?.side.set(a["sources"] as? [[String: Any]] ?? [], sel: a["sel"] as? String)
      } else if call.method == "title", let a = call.arguments as? [String: Any] {
        self?.setTitle(a["text"] as? String ?? "", editable: a["editable"] as? Bool ?? false)
      } else if call.method == "menu", let a = call.arguments as? [String: Any] {
        return self?.popMenu(a, result) ?? result(-1)
      } else if call.method == "popup", let a = call.arguments as? [String: Any], let v = self?.flutterView {
        return NativePopup.shared.show(a, in: v, result)
      } else if call.method == "menu", let spec = call.arguments as? [[String: Any]] {
        AppMenu.shared.send = { [weak self] id in self?.menuAction(id) }
        AppMenu.shared.build(spec)
      } else if call.method == "lang", let l = call.arguments as? String {
        uiLang = l
      } else if call.method == "font", let f = call.arguments as? Double {
        let k = CGFloat(f / 14)
        if k != chatFontScale {
          chatFontScale = k
          self?.applyFont()
        }
      } else if call.method == "appearance", let t = call.arguments as? String {
        NSApp.appearance = t == "dark" ? NSAppearance(named: .darkAqua) : t == "light" ? NSAppearance(named: .aqua) : nil
      } else if call.method == "clearFind" {
        if let f = self?.window?.toolbar?.items.first(where: { $0.itemIdentifier.rawValue == "find" })?.view as? NSSearchField {
          f.stringValue = ""
        }
      } else if call.method == "chrome", let picking = call.arguments as? Bool {
        self?.chrome(picking)
      } else if call.method == "pickFolder" {
        return self?.pickFolder(result) ?? result(nil)
      } else if call.method == "pickFiles" {
        return self?.pickFiles(call.arguments as? String == "images", result) ?? result(nil)
      } else if call.method == "speak", let a = call.arguments as? [String: Any] {
        self?.speak(a["text"] as? String ?? "")
      } else if call.method == "open", let u = call.arguments as? String, let url = URL(string: u),
                ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
        NSWorkspace.shared.open(url)
      } else if call.method == "openFolder", let p = call.arguments as? String {
        // 只開資料夾（在 Finder 裡顯示），不會執行檔案
        var dir: ObjCBool = false
        if FileManager.default.fileExists(atPath: p, isDirectory: &dir), dir.boolValue {
          NSWorkspace.shared.open(URL(fileURLWithPath: p, isDirectory: true))
        }
      } else if call.method == "prompt", let a = call.arguments as? [String: Any] {
        return self?.side.askValue(a["title"] as? String ?? "", a["value"] as? String ?? "", result) ?? result(nil)
      } else if call.method == "compact" {
        if let m = call.arguments as? [String: Any] {
          let w = (m["w"] as? NSNumber)?.doubleValue ?? 460, h = (m["h"] as? NSNumber)?.doubleValue ?? 620
          self?.compact(true, size: NSSize(width: w, height: h))
        } else {
          self?.compact(call.arguments as? Bool ?? false)
        }
      } else if call.method == "focus" {
        if self?.window?.isMiniaturized == true { self?.window?.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        self?.window?.makeKeyAndOrderFront(nil)
      } else if call.method == "dictate" {
        self?.dictation.lang = call.arguments as? String ?? ""
        self?.dictation.toggle()
      } else if call.method == "shape", let a = call.arguments as? [String: Any] {
        self?.quickShape(a)
      } else if call.method == "quickInfo" {
        return result(["anchor": self?.quickAnchor ?? "bottom", "w": Self.quickCanvas.width, "h": Self.quickCanvas.height])
      } else if call.method == "close" {
        NSApp.terminate(nil)
      } else if call.method == "hide" {
        self?.scrim(false)
        self?.window?.orderOut(nil)
      } else if call.method == "cursorName" {
        let c = NSCursor.current
        return result(c == NSCursor.pointingHand ? "hand" : c == NSCursor.iBeam ? "ibeam" : c == NSCursor.arrow ? "arrow" : "other")
      } else if call.method == "show" {
        NSApp.activate(ignoringOtherApps: true)
        self?.window?.makeKeyAndOrderFront(nil)
      } else if call.method == "scrim" {
        self?.scrim(call.arguments as? Bool ?? false)
      } else if call.method == "quickScreen" {
        self?.quickToScreen()
      } else if call.method == "drag" {
        if let e = NSApp.currentEvent { self?.window?.performDrag(with: e) }
      }
      result(nil)
    }
    if ProcessInfo.processInfo.environment["KINTOUN_UI"] == "quick" {
      setupQuick(vc)
      return
    }

    let split = NSSplitViewController()
    let sItem = NSSplitViewItem(sidebarWithViewController: side)
    sItem.minimumThickness = 220
    sItem.maximumThickness = 380
    sItem.canCollapse = true
    sideItem = sItem
    split.addSplitViewItem(sItem)
    let cItem = NSSplitViewItem(viewController: vc)
    cItem.minimumThickness = 460
    split.addSplitViewItem(cItem)

    // 測試 Windows 版畫面（Flutter 自己畫側欄和工具列）
    let flutterOnly = ProcessInfo.processInfo.environment["KINTOUN_FLUTTER_SIDEBAR"] != nil
    window.contentViewController = flutterOnly ? vc : split
    if !flutterOnly { window.styleMask.insert(.fullSizeContentView) }
    window.titleVisibility = .hidden
    window.title = L("筋斗雲")
    window.toolbarStyle = .unified
    let tb = NSToolbar(identifier: "chat")
    tb.delegate = self
    tb.displayMode = .iconOnly
    tb.allowsUserCustomization = false
    // 標題放在 ＋ 和搜尋框中間（不用系統的「置中」，那是對整個右邊置中，右邊有搜尋框時看起來偏右）
    if !flutterOnly { window.toolbar = tb }
    if !flutterOnly { ToolbarJelly.shared.install(on: window) }
    window.setContentSize(NSSize(width: 1120, height: 740))
    window.contentMinSize = NSSize(width: 760, height: 480)
    if !flutterOnly { split.splitView.setPosition(270, ofDividerAt: 0) }
    if ProcessInfo.processInfo.environment["GOKU_DARK"] != nil { NSApp.appearance = NSAppearance(named: .darkAqua) }
    window.center()
    // 等 App 啟動完才顯示：啟動途中就秀出來的話，Flutter 跟螢幕同步的計時接不上，
    // 每一格的時間都卡住（按鈕的玻璃動畫完全不動、還一直重畫吃 CPU）
    DispatchQueue.main.async { [weak self] in
      NSApp.activate(ignoringOtherApps: true)
      window.makeKeyAndOrderFront(nil)
      self?.side.focus()
    }
  }

  @objc private func noop() {}

  // ── 快速提問（點人物跳出來的半透明小視窗，像 Siri）──
  /// 鋪在快速提問下面、看不見的「接點擊」視窗（每個螢幕一個）：點到外面只關掉快速提問，
  /// 不會點到桌面（macOS 點桌面會把所有視窗推開、顯示桌面）
  private var scrims: [NSWindow] = []

  private func scrim(_ on: Bool) {
    scrims.forEach { $0.orderOut(nil) }
    scrims = []
    guard on, let w = window, w.isVisible else { return }
    for scr in NSScreen.screens {
      let s = QuickScrim(contentRect: scr.frame, styleMask: .borderless, backing: .buffered, defer: false)
      s.isOpaque = false
      s.backgroundColor = NSColor.black.withAlphaComponent(0.004) // 完全透明的地方點不到
      s.hasShadow = false
      s.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue - 1)
      s.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
      s.isReleasedWhenClosed = false
      let v = ScrimView(frame: NSRect(origin: .zero, size: scr.frame.size))
      v.onDown = { [weak self] in self?.ch.invokeMethod("outside", arguments: nil) }
      s.contentView = v
      s.orderFront(nil)
      scrims.append(s)
    }
    w.orderFront(nil)
  }

  /// 有回答了：視窗滑到螢幕中間偏上（跟 Siri 一樣）
  private func quickToScreen() {
    guard let w = window, let scr = w.screen ?? NSScreen.main else { return }
    let vis = scr.visibleFrame, size = w.frame.size
    // 面板在畫布正中間（上下各留 (畫布高−600)/2）；面板頂端放在螢幕上面 1/10 的地方
    let pad = (size.height - 600) / 2
    var o = NSPoint(x: vis.midX - size.width / 2, y: vis.maxY - max(24, vis.height * 0.1) + pad - size.height)
    o.x = min(max(o.x, vis.minX), vis.maxX - size.width)
    o.y = min(max(o.y, vis.minY - pad + 8), vis.maxY - size.height + pad - 8)
    quickAnchor = "center"
    NSAnimationContext.runAnimationGroup { c in
      c.duration = 0.45
      c.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 1.0, 0.3, 1)
      w.animator().setFrame(NSRect(origin: o, size: size), display: true)
    }
  }

  private var blurs: [NSView] = []
  private var quickBox: NSView?
  /// 內容貼著哪一邊：bottom（在人物上面，往上長）、top（在人物下面，往下長）、center（螢幕中間）
  private var quickAnchor = "bottom"
  private var resignObs: NSObjectProtocol?
  /// 快速提問的畫布大小：固定不變，玻璃在裡面變形（改視窗大小會一頓一頓的）
  static let quickCanvas = NSSize(width: 720, height: 720)

  /// 視窗本身透明、沒有邊框；後面放系統的模糊玻璃（NSVisualEffectView），形狀由 Dart 每一格告訴我們
  private func setupQuick(_ vc: FlutterViewController) {
    guard let w = window else { return }
    vc.backgroundColor = .clear
    w.setFrameAutosaveName("")
    w.isRestorable = false // 不要讓系統記住這個小視窗；不然下次打開的聊天視窗會被放到這裡、縮成最小
    // Flutter 放在分割視窗裡（跟聊天視窗一樣）；直接當視窗內容的話這個視窗裡 Flutter 收不到點擊
    let split = NSSplitViewController()
    let item = NSSplitViewItem(viewController: vc)
    item.canCollapse = false
    item.minimumThickness = 300 // 不要被擠成 0（畫圖引擎遇到 0 大小會當掉）
    split.addSplitViewItem(item)
    w.contentViewController = split
    quickBox = w.contentView?.superview
    // 有標題列的視窗、但標題列透明又藏起按鈕
    w.styleMask.insert(.fullSizeContentView)
    w.styleMask.remove(.resizable)
    w.titlebarAppearsTransparent = true
    w.titleVisibility = .hidden
    for b in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] { w.standardWindowButton(b)?.isHidden = true }
    w.isOpaque = false
    // 幾乎看不見的底色：整個透明的視窗系統會當成「被蓋住」，Flutter 就停止畫圖；也讓點到玻璃外面時收得到（關掉）
    w.backgroundColor = NSColor.black.withAlphaComponent(0.004)
    w.hasShadow = false
    w.level = .floating
    // 不能用「拖背景移動」：Flutter 的畫面是透明的，會把每次點擊都當成拖視窗。改由 Dart 在玻璃上按住時叫 drag
    w.isMovableByWindowBackground = false
    w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    w.appearance = NSAppearance(named: .darkAqua) // 跟 Siri 一樣是深色玻璃
    let size = Self.quickCanvas
    let m = NSEvent.mouseLocation
    let at = ProcessInfo.processInfo.environment["KINTOUN_QUICK_AT"] ?? ""
    let nums = at.split(separator: ",").compactMap { Double($0) }
    let primaryH = NSScreen.screens.first?.frame.maxY ?? 0
    var o: NSPoint
    var vis: NSRect
    if at == "center" {
      vis = (NSScreen.screens.first { NSMouseInRect(m, $0.frame, false) } ?? NSScreen.main)?.visibleFrame ?? .zero
      quickAnchor = "center"
      o = NSPoint(x: vis.midX - size.width / 2, y: vis.midY - size.height / 2)
    } else if nums.count == 3 {
      // 人物的中線、頭頂、腳底（左上角原點）→ 換成系統的左下角原點
      let cx = nums[0], head = primaryH - nums[1], feet = primaryH - nums[2]
      let p = NSPoint(x: cx, y: (head + feet) / 2)
      vis = (NSScreen.screens.first { NSMouseInRect(p, $0.frame, false) } ?? NSScreen.main)?.visibleFrame ?? .zero
      // 預設放在頭頂上方；上面放不下（至少要放得下回答面板）才放到腳底下
      if head + 600 <= vis.maxY || feet - 600 < vis.minY {
        // 畫布四邊留 50 給陰影：玻璃底邊離頭頂 8
        quickAnchor = "bottom"
        o = NSPoint(x: cx - size.width / 2, y: head + 8 - 50)
      } else {
        quickAnchor = "top"
        o = NSPoint(x: cx - size.width / 2, y: feet - 8 + 50 - size.height)
      }
    } else {
      vis = (NSScreen.screens.first { NSMouseInRect(m, $0.frame, false) } ?? NSScreen.main)?.visibleFrame ?? .zero
      quickAnchor = m.y < vis.midY ? "bottom" : "top"
      o = NSPoint(x: m.x - size.width / 2, y: quickAnchor == "bottom" ? m.y + 30 : m.y - 30 - size.height)
    }
    o.x = min(max(o.x, vis.minX), vis.maxX - size.width)
    o.y = min(max(o.y, vis.minY), vis.maxY - size.height)
    w.setFrame(NSRect(origin: o, size: size), display: false)
    // 點到別的地方（視窗不再是作用中）：告訴 Dart，讓它決定要不要關
    resignObs = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: w, queue: .main) { [weak self] _ in
      // 等一下再看焦點去哪：被自己的提示框、選檔視窗拿走不算（例如按麥克風跳出「沒有麥克風」）
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
        guard let self, let w = self.window, !w.isKeyWindow else { return }
        if NSApp.isActive, let k = NSApp.keyWindow, k !== w { return }
        self.ch.invokeMethod("blur", arguments: nil)
      }
    }
    // 跟聊天視窗一樣，等 App 啟動完才顯示（不然動畫的計時會卡住）
    DispatchQueue.main.async {
      NSApp.activate(ignoringOtherApps: true)
      w.makeKeyAndOrderFront(nil)
    }
  }

  /// Dart 每一格送來：{rects: [[x, y, w, h, 圓角, 透明度]], final}。只擺玻璃，視窗大小不變
  private func quickShape(_ a: [String: Any]) {
    guard let w = window, let box = quickBox, let content = w.contentView else { return }
    let rects = (a["rects"] as? [[NSNumber]] ?? []).map { $0.map { CGFloat($0.doubleValue) } }
    while blurs.count < rects.count {
      // macOS 26 以後用系統真正的 Liquid Glass（跟 Siri 一樣會透出後面的顏色、邊緣有光）；舊系統用模糊
      let v: NSView
      if #available(macOS 26.0, *), ProcessInfo.processInfo.environment["KINTOUN_QUICK_BLUR"] == nil {
        let g = NSGlassEffectView()
        g.style = .regular
        g.tintColor = NSColor.black.withAlphaComponent(0.18)
        v = g
      } else {
        let b = NSVisualEffectView()
        b.material = .hudWindow
        b.blendingMode = .behindWindow
        b.state = .active
        v = b
      }
      box.addSubview(v, positioned: .below, relativeTo: content)
      blurs.append(v)
    }
    let H = box.bounds.height
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for (i, v) in blurs.enumerated() {
      guard i < rects.count, rects[i].count >= 5, rects[i][2] > 1, rects[i][3] > 1 else { v.isHidden = true; continue }
      let r = rects[i]
      v.isHidden = false
      // Dart 給的是左上角原點；這一層是左下角原點
      v.frame = NSRect(x: r[0], y: H - r[1] - r[3], width: r[2], height: r[3])
      let rad = min(r[4], r[2] / 2, r[3] / 2)
      if #available(macOS 26.0, *), let g = v as? NSGlassEffectView {
        g.cornerRadius = rad
      } else if let b = v as? NSVisualEffectView, b.maskImage?.capInsets.top != rad {
        b.maskImage = Self.roundMask(rad)
      }
      v.alphaValue = r.count >= 6 ? r[5] : 1
    }
    CATransaction.commit()
    if a["final"] as? Bool == true {
      w.invalidateShadow()
      // 系統的玻璃元件有自己的游標區域，滑鼠移過去會把 Flutter 設好的手指游標蓋回箭頭
      //（輸入框正常是因為輸入法元件自己會設文字游標）：玻璃大小變完就把它們的游標區域拿掉
      for v in blurs { Self.dropCursor(v) }
      w.invalidateCursorRects(for: content)
    }
  }

  private static func dropCursor(_ v: NSView) {
    v.trackingAreas.forEach { v.removeTrackingArea($0) }
    v.discardCursorRects()
    v.subviews.forEach { dropCursor($0) }
  }

  /// 圓角遮罩（可以拉伸，四個角不變形）
  private static func roundMask(_ r: CGFloat) -> NSImage {
    let d = r * 2 + 1
    let img = NSImage(size: NSSize(width: d, height: d), flipped: false) { rect in
      NSColor.black.setFill()
      NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
      return true
    }
    img.capInsets = NSEdgeInsets(top: r, left: r, bottom: r, right: r)
    img.resizingMode = .stretch
    return img
  }

  /// 小視窗：收起側欄、縮小，放在滑鼠旁邊（點人物打開時，像泡泡一樣）
  private func compact(_ on: Bool, size: NSSize = NSSize(width: 460, height: 620)) {
    guard let w = window else { return }
    sideItem?.isCollapsed = on
    guard on else { return }
    w.contentMinSize = NSSize(width: 360, height: 400)
    let m = NSEvent.mouseLocation
    let vis = (NSScreen.screens.first { NSMouseInRect(m, $0.frame, false) } ?? w.screen ?? NSScreen.main)?.visibleFrame ?? .zero
    var o = NSPoint(x: m.x - size.width - 20, y: m.y - size.height / 2)
    if o.x < vis.minX { o.x = m.x + 20 }
    o.x = min(max(o.x, vis.minX), vis.maxX - size.width)
    o.y = min(max(o.y, vis.minY), vis.maxY - size.height)
    // 等側欄收好再改大小，不然會被分割視窗的最小寬度撐回去
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
      w.setFrame(NSRect(origin: o, size: size), display: true, animate: false)
    }
  }

  // ── 朗讀：系統內建語音，照文字挑語言 ──
  private let voice = AVSpeechSynthesizer()

  private func speak(_ text: String) {
    voice.delegate = self
    voice.stopSpeaking(at: .immediate)
    if text.isEmpty { return }
    let u = AVSpeechUtterance(string: text)
    let lang: String
    if text.unicodeScalars.contains(where: { (0x3040...0x30FF).contains($0.value) }) {
      lang = "ja-JP"
    } else if text.unicodeScalars.contains(where: { (0x4E00...0x9FFF).contains($0.value) }) {
      lang = "zh-TW"
    } else {
      lang = "en-US"
    }
    u.voice = AVSpeechSynthesisVoice(language: lang)
    voice.speak(u)
  }

  func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
    ch.invokeMethod("spoken", arguments: nil)
  }

  /// 系統原生的彈出選單，放在 Flutter 指定的位置
  private var menuResult: FlutterResult?
  private func popMenu(_ a: [String: Any], _ result: @escaping FlutterResult) {
    guard let v = flutterView else { return result(-1) }
    let m = NSMenu()
    let checked = a["checked"] as? Int ?? -1
    for (i, t) in (a["items"] as? [String] ?? []).enumerated() {
      let it = NSMenuItem(title: t, action: #selector(menuPicked(_:)), keyEquivalent: "")
      it.target = self
      it.tag = i
      it.state = i == checked ? .on : .off
      m.addItem(it)
    }
    let x = CGFloat((a["x"] as? NSNumber)?.doubleValue ?? 0)
    let y = CGFloat((a["y"] as? NSNumber)?.doubleValue ?? 0)
    let p = NSPoint(x: x, y: v.isFlipped ? y : v.bounds.height - y)
    menuResult = result
    let picked = m.popUp(positioning: nil, at: p, in: v)
    if !picked, let r = menuResult { menuResult = nil; r(-1) }
  }

  @objc private func menuPicked(_ it: NSMenuItem) {
    menuResult?(it.tag)
    menuResult = nil
  }

  /// 開新對話（選 AI）時，右上角的搜尋和選單先藏起來
  /// 選單列點的：系統這邊能做的直接做，其他交給 Dart
  private func menuAction(_ id: String) {
    switch id {
    case "new": newChat()
    case "askDelete": askDelete()
    case "addSSH": addSSH()
    case "addAPI": addAPI()
    case "addACP": addACP()
    case "find":
      if let f = window?.toolbar?.items.first(where: { $0.itemIdentifier.rawValue == "find" })?.view, f.window != nil {
        window?.makeFirstResponder(f)
      }
    case "search": side.focusSearch()
    case "renameTitle":
      if titleField.isEditable { window?.makeFirstResponder(titleField) }
    default: ch.invokeMethod("menu", arguments: id)
    }
  }

  private func applyFont() {
    titleField.font = .systemFont(ofSize: 13 * chatFontScale, weight: .semibold)
    side.refont()
  }

  private func chrome(_ picking: Bool) {
    guard let tb = window?.toolbar else { return }
    for it in tb.items where it.itemIdentifier == ID.find || it.itemIdentifier == ID.more {
      if #available(macOS 15.0, *) { it.isHidden = picking }
    }
  }

  private func pickFolder(_ result: @escaping FlutterResult) {
    guard let w = window else { return result(nil) }
    let p = NSOpenPanel()
    p.canChooseFiles = false
    p.canChooseDirectories = true
    p.canCreateDirectories = true
    p.message = L("選 AI 要工作的專案資料夾")
    p.beginSheetModal(for: w) { r in result(r == .OK ? p.url?.path : nil) }
  }

  private func pickFiles(_ images: Bool, _ result: @escaping FlutterResult) {
    guard let w = window else { return result(nil) }
    let p = NSOpenPanel()
    p.allowsMultipleSelection = true
    p.canChooseDirectories = false
    if images { p.allowedContentTypes = [.image] }
    p.message = images ? L("選要一起送出的圖片") : L("選要一起送出的檔案")
    p.beginSheetModal(for: w) { r in result(r == .OK ? p.urls.map { $0.path } : nil) }
  }

  @objc private func gitPanel() { ch.invokeMethod("git", arguments: nil) }
  @objc private func reveal() { ch.invokeMethod("reveal", arguments: nil) }
  @objc private func copyAll() { ch.invokeMethod("copyAll", arguments: nil) }

  @objc private func openSettings() { ch.invokeMethod("settings", arguments: nil) }

  /// 刪除前先問一次
  @objc private func askDelete() {
    guard let w = window else { return }
    let a = NSAlert()
    a.messageText = L("刪除這段對話？")
    a.informativeText = L("對話紀錄會移到垃圾桶，需要時可以從垃圾桶救回來。")
    a.alertStyle = .warning
    a.addButton(withTitle: L("刪除")).hasDestructiveAction = true
    a.addButton(withTitle: L("取消"))
    a.beginSheetModal(for: w) { [weak self] r in
      if r == .alertFirstButtonReturn { self?.ch.invokeMethod("deleteCur", arguments: nil) }
    }
  }
  @objc private func found(_ f: NSSearchField) { ch.invokeMethod("find", arguments: f.stringValue) }

  // ── 標題：工具列正中間，點一下就能改 ──
  private let titleField: NSTextField = {
    let f = NSTextField(string: "")
    f.isBordered = false
    f.drawsBackground = false
    f.focusRingType = .none
    f.alignment = .center
    f.font = .systemFont(ofSize: 13, weight: .semibold)
    f.lineBreakMode = .byTruncatingTail
    f.cell?.usesSingleLineMode = true
    f.isEditable = false
    return f
  }()
  private var titleText = ""

  func setTitle(_ t: String, editable: Bool) {
    titleText = t
    titleField.stringValue = t
    titleField.isEditable = editable
    titleField.isSelectable = editable
    titleField.toolTip = editable ? L("點一下改名字") : nil
  }

  @objc private func titleDone() {
    let t = titleField.stringValue.trimmingCharacters(in: .whitespaces)
    if t.isEmpty { titleField.stringValue = titleText; return }
    if t != titleText {
      titleText = t
      ch.invokeMethod("retitle", arguments: t)
    }
    window?.makeFirstResponder(nil)
  }

  @objc private func newChat() {
    side.clear()
    ch.invokeMethod("new", arguments: nil)
  }

  // ── 新增來源：SSH 遠端、自訂 AI 網址、其他 ACP 指令 ──
  @objc private func addSSH() {
    side.form(L("新增 SSH 來源"), L("連到 VPS 等主機，直接用那台已經裝好、登入好的 Claude Code。連線沿用你的 ~/.ssh/config（要能免密碼登入）。"),
              [(L("名稱"), L("例如：家裡 VPS"), false), (L("主機"), L("user@host 或 ~/.ssh/config 的別名"), false), (L("跳板（可空白）"), L("例如 user@jump-host"), false)]) { [weak self] v in
      self?.ch.invokeMethod("addSource", arguments: ["kind": "ssh", "name": v[0], "host": v[1], "jump": v[2]])
    }
  }

  @objc private func addAPI() {
    side.form(L("新增 AI 網址"), L("OpenAI 相容的網址（例如自己架的 Ollama、LM Studio 或其他服務）。金鑰存在系統鑰匙圈。"),
              [(L("名稱"), L("例如：家裡的 Ollama"), false), (L("網址"), L("https://…/v1 或 http://localhost:11434/v1"), false), (L("模型"), L("例如 llama3.1"), false), (L("金鑰（可空白）"), "", true)]) { [weak self] v in
      self?.ch.invokeMethod("addSource", arguments: ["kind": "api", "name": v[0], "url": v[1], "model": v[2], "key": v[3]])
    }
  }

  @objc private func addACP() {
    side.form(L("新增 ACP 指令"), L("其他支援 Agent Client Protocol 的 AI 指令。"),
              [(L("名稱"), L("例如：Gemini CLI"), false), (L("指令"), L("例如 gemini --experimental-acp"), false)]) { [weak self] v in
      self?.ch.invokeMethod("addSource", arguments: ["kind": "acp", "name": v[0], "command": v[1]])
    }
  }

  private enum ID {
    static let list = NSToolbarItem.Identifier("list")
    static let new = NSToolbarItem.Identifier("new")
    static let find = NSToolbarItem.Identifier("find")
    static let act = NSToolbarItem.Identifier("act")
    static let more = NSToolbarItem.Identifier("more")
    static let title = NSToolbarItem.Identifier("title")
  }

  func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
    [.flexibleSpace, .toggleSidebar, ID.list, .sidebarTrackingSeparator, ID.new, .flexibleSpace, ID.title, .flexibleSpace, ID.find, ID.more]
  }

  func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
    toolbarDefaultItemIdentifiers(toolbar)
  }

  func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier id: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
    func img(_ n: String, _ label: String) -> NSImage? { NSImage(systemSymbolName: n, accessibilityDescription: label) }
    func menu(_ titles: [String]) -> NSMenu {
      let m = NSMenu()
      for t in titles { m.addItem(t == "-" ? .separator() : NSMenuItem(title: t, action: nil, keyEquivalent: "")) }
      return m
    }
    switch id {
    case ID.list:
      let it = NSMenuToolbarItem(itemIdentifier: id)
      it.image = img("plus.rectangle.on.folder", L("新增來源"))
      it.showsIndicator = false
      let m = NSMenu()
      for (t, a) in [(L("新增 SSH 來源…"), #selector(addSSH)), (L("新增 AI 網址…"), #selector(addAPI)), (L("新增 ACP 指令…"), #selector(addACP))] {
        let x = NSMenuItem(title: t, action: a, keyEquivalent: "")
        x.target = self
        m.addItem(x)
      }
      it.menu = m
      it.label = L("來源")
      return it
    case ID.new:
      let it = NSToolbarItem(itemIdentifier: id)
      it.target = self
      it.action = #selector(newChat)
      it.image = img("plus", L("新對話"))
      it.label = L("新對話")
      it.isBordered = true
      return it
    case ID.find:
      // 對話中搜尋（跟 Siri 一樣放右上角）
      // 固定寬度的搜尋框：點了只出現藍框，不會伸縮、不會把標題擠歪
      let it = NSToolbarItem(itemIdentifier: id)
      let f = NSSearchField()
      // 看得到外框的搜尋框
      f.isBezeled = true
      f.bezelStyle = .roundedBezel
      f.placeholderString = L("搜尋這段對話")
      f.sendsSearchStringImmediately = true
      f.target = self
      f.action = #selector(found(_:))
      f.translatesAutoresizingMaskIntoConstraints = false
      f.widthAnchor.constraint(equalToConstant: 200).isActive = true
      it.view = f
      it.label = L("搜尋")
      return it
    case ID.act:
      let it = NSToolbarItem(itemIdentifier: id)
      it.target = self
      it.action = #selector(askDelete)
      it.image = img("trash", L("刪除"))
      it.label = L("刪除")
      it.isBordered = true
      return it
    case ID.more:
      let it = NSMenuToolbarItem(itemIdentifier: id)
      it.image = img("ellipsis", L("更多"))
      it.label = L("更多")
      it.showsIndicator = false
      let m = NSMenu()
      for (t, a) in [(L("Git 面板"), #selector(gitPanel)), (L("在 Finder 中顯示資料夾"), #selector(reveal)), ("-", nil), (L("複製整段對話"), #selector(copyAll)), ("-", nil), (L("設定…"), #selector(openSettings)), ("-", nil), (L("刪除這段對話…"), #selector(askDelete))] as [(String, Selector?)] {
        if t == "-" { m.addItem(.separator()); continue }
        let x = NSMenuItem(title: t, action: a, keyEquivalent: "")
        x.target = self
        if a == #selector(askDelete) {
          x.attributedTitle = NSAttributedString(string: t, attributes: [.foregroundColor: NSColor.systemRed])
        }
        m.addItem(x)
      }
      it.menu = m
      return it
    case ID.title:
      let it = NSToolbarItem(itemIdentifier: id)
      titleField.target = self
      titleField.action = #selector(titleDone)
      titleField.translatesAutoresizingMaskIntoConstraints = false
      titleField.widthAnchor.constraint(lessThanOrEqualToConstant: 280).isActive = true
      titleField.widthAnchor.constraint(greaterThanOrEqualToConstant: 120).isActive = true
      it.view = titleField
      it.label = L("標題")
      return it
    default:
      return NSToolbarItem(itemIdentifier: id)
    }
  }
}

/// 側欄的一列：來源（可折疊，有圖示）、資料夾小標題、對話
final class SideNode: NSObject {
  enum Kind { case source, group, session }
  let kind: Kind
  let key: String
  let title: String
  let date: String
  let symbol: String
  let image: String?
  var pinned = false
  var removable = false
  var remote = false
  var children: [SideNode] = []
  init(_ kind: Kind, key: String, title: String, date: String = "", symbol: String = "", image: String? = nil) {
    self.kind = kind; self.key = key; self.title = title; self.date = date; self.symbol = symbol; self.image = image
  }
}

/// 左邊側欄：搜尋框＋依「來源」（本機 Claude Code、VPS、agy…）折疊的對話清單。
/// 來源可以按右鍵換圖示、改名字。
/// 介面語言（zh／ja／en）：一開始看 -AppleLanguages（管家打開時給的），之後 Dart 會再送來
var uiLang: String = {
  let l = (UserDefaults.standard.stringArray(forKey: "AppleLanguages")?.first ?? "zh").lowercased()
  if l.hasPrefix("zh") { return l.contains("hans") || l.hasSuffix("-cn") ? "cn" : "zh" }
  let main = String(l.prefix(2))
  return uiLangs.contains(main) ? main : "en"
}()

/// 除了繁體中文以外的語言，順序跟 i18n.json 每一列的譯文一樣
let uiLangs = ["ja", "en", "ko", "cn", "es", "ar", "th"]

/// 翻譯：跟 Flutter 用同一份字典（App.framework 裡的 assets/i18n.json）
private let i18n: (dict: [String: [String]], rules: [(NSRegularExpression, [String])]) = {
  guard let fw = Bundle.main.privateFrameworksURL?.appendingPathComponent("App.framework/Resources/flutter_assets/assets/i18n.json"),
        let data = try? Data(contentsOf: fw),
        let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return ([:], []) }
  let dict = j["dict"] as? [String: [String]] ?? [:]
  let rules = (j["rules"] as? [[String]] ?? []).compactMap { r -> (NSRegularExpression, [String])? in
    guard r.count >= 3, let re = try? NSRegularExpression(pattern: r[0]) else { return nil }
    return (re, Array(r.dropFirst()))
  }
  return (dict, rules)
}()

func L(_ s: String) -> String {
  if uiLang == "zh" { return s }
  let i = uiLangs.firstIndex(of: uiLang) ?? 1
  // 還沒翻的先用英文
  func pick(_ row: [String]) -> String? {
    if row.count > i, !row[i].isEmpty { return row[i] }
    return row.count > 1 && !row[1].isEmpty ? row[1] : nil
  }
  if let row = i18n.dict[s], let v = pick(row) { return v }
  let ns = s as NSString
  for (re, row) in i18n.rules {
    guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { continue }
    guard var out = pick(row) else { break }
    for g in stride(from: m.numberOfRanges - 1, through: 1, by: -1) {
      let r = m.range(at: g)
      out = out.replacingOccurrences(of: "$\(g)", with: r.location == NSNotFound ? "" : L(ns.substring(with: r)))
    }
    return out
  }
  return s
}

/// 設定裡的聊天文字大小（14 = 原本），側欄和標題跟著縮放
var chatFontScale: CGFloat = 1

final class ChatSidebar: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate, NSMenuDelegate {
  var send: ((String, Any?) -> Void)?
  private var roots: [SideNode] = []
  private var collapsed: Set<String> = []
  private let outline = NSOutlineView()
  private var quiet = false
  private let searchField = NSSearchField()

  override func loadView() {
    let root = NSView()
    let search = searchField
    search.isBezeled = true
    search.bezelStyle = .roundedBezel
    search.placeholderString = L("搜尋對話")
    search.sendsSearchStringImmediately = true
    search.target = self
    search.action = #selector(searched(_:))
    search.translatesAutoresizingMaskIntoConstraints = false
    root.addSubview(search)

    let col = NSTableColumn(identifier: .init("c"))
    outline.addTableColumn(col)
    outline.outlineTableColumn = col
    outline.headerView = nil
    outline.style = .sourceList
    outline.rowSizeStyle = .custom
    outline.indentationPerLevel = 0
    outline.backgroundColor = .clear
    outline.dataSource = self
    outline.delegate = self
    let menu = NSMenu()
    menu.delegate = self
    outline.menu = menu
    let scroll = NSScrollView()
    scroll.documentView = outline
    scroll.drawsBackground = false
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.translatesAutoresizingMaskIntoConstraints = false
    root.addSubview(scroll)
    NSLayoutConstraint.activate([
      search.topAnchor.constraint(equalTo: root.safeAreaLayoutGuide.topAnchor, constant: 6),
      search.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
      search.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
      scroll.topAnchor.constraint(equalTo: search.bottomAnchor, constant: 8),
      scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor),
      scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
      scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor),
    ])
    view = root
  }

  func focus() { view.window?.makeFirstResponder(outline) }

  @objc private func searched(_ f: NSSearchField) { send?("search", f.stringValue) }

  func focusSearch() { view.window?.makeFirstResponder(searchField) }

  func clear() {
    quiet = true
    outline.deselectAll(nil)
    quiet = false
  }

  private var last: ([[String: Any]], String?) = ([], nil)
  /// 文字大小改了：用上次的資料重畫一次
  func refont() {
    let sel = outline.selectedRow >= 0 ? (outline.item(atRow: outline.selectedRow) as? SideNode)?.key : last.1
    set(last.0, sel: sel)
  }

  /// Dart 送來的：[{id, name, symbol, image?, collapsed, rows:[{group}|{key,title,date}]}]
  func set(_ sources: [[String: Any]], sel: String?) {
    last = (sources, sel)
    quiet = true
    let top = outline.enclosingScrollView?.contentView.bounds.origin
    roots = sources.map { s in
      let id = s["id"] as? String ?? ""
      let n = SideNode(.source, key: id, title: s["name"] as? String ?? "",
                       symbol: s["symbol"] as? String ?? "bubble.left", image: s["image"] as? String)
      n.removable = s["removable"] as? Bool ?? false
      n.remote = s["remote"] as? Bool ?? false
      if s["collapsed"] as? Bool == true { collapsed.insert(id) } else { collapsed.remove(id) }
      n.children = (s["rows"] as? [[String: String]] ?? []).map { r in
        if let g = r["group"] { return SideNode(.group, key: "", title: g) }
        let x = SideNode(.session, key: r["key"] ?? "", title: r["title"] ?? "", date: r["date"] ?? "")
        x.pinned = r["pinned"] == "1"
        return x
      }
      return n
    }
    outline.reloadData()
    for r in roots where !collapsed.contains(r.key) { outline.expandItem(r) }
    if let sel = sel, let n = roots.flatMap({ $0.children }).first(where: { $0.key == sel }) {
      let row = outline.row(forItem: n)
      if row >= 0 { outline.selectRowIndexes([row], byExtendingSelection: false) }
    } else {
      outline.deselectAll(nil)
    }
    if let top = top { outline.enclosingScrollView?.contentView.scroll(to: top) }
    quiet = false
  }

  func outlineView(_ o: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
    item == nil ? roots.count : (item as? SideNode)?.children.count ?? 0
  }

  func outlineView(_ o: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
    item == nil ? roots[index] : (item as! SideNode).children[index]
  }

  func outlineView(_ o: NSOutlineView, isItemExpandable item: Any) -> Bool { (item as? SideNode)?.kind == .source }

  /// 來源當成側欄的分段標題（跟 Finder 側欄一樣，滑過去才出現「隱藏／顯示」）
  func outlineView(_ o: NSOutlineView, isGroupItem item: Any) -> Bool { (item as? SideNode)?.kind == .source }

  func outlineView(_ o: NSOutlineView, shouldSelectItem item: Any) -> Bool { (item as? SideNode)?.kind == .session }

  func outlineView(_ o: NSOutlineView, heightOfRowByItem item: Any) -> CGFloat {
    switch (item as? SideNode)?.kind {
    case .source: return (34 * chatFontScale).rounded()
    case .group: return (22 * chatFontScale).rounded()
    default: return (52 * chatFontScale).rounded()
    }
  }

  func outlineViewItemDidExpand(_ n: Notification) { report(n, false) }
  func outlineViewItemDidCollapse(_ n: Notification) { report(n, true) }

  private func report(_ n: Notification, _ c: Bool) {
    guard !quiet, let it = n.userInfo?["NSObject"] as? SideNode else { return }
    if c { collapsed.insert(it.key) } else { collapsed.remove(it.key) }
    send?("collapse", ["source": it.key, "collapsed": c])
  }

  func outlineViewSelectionDidChange(_ notification: Notification) {
    guard !quiet, let n = outline.item(atRow: outline.selectedRow) as? SideNode, n.kind == .session else { return }
    send?("select", n.key)
  }

  /// 內建的 AI 圖示（放在 Flutter 的 assets/ai/）。Copilot 官方是單色，跟著文字顏色。
  static func logo(_ name: String) -> NSImage? {
    guard let fw = Bundle.main.privateFrameworksPath,
          let img = NSImage(contentsOfFile: "\(fw)/App.framework/Resources/flutter_assets/assets/ai/\(name).png")
    else { return nil }
    img.isTemplate = name == "copilot"
    return img
  }

  func outlineView(_ o: NSOutlineView, rowViewForItem item: Any) -> NSTableRowView? {
    let r = SideRow()
    r.isSession = (item as? SideNode)?.kind == .session
    // 下一列也是對話才畫分隔線
    let row = o.row(forItem: item)
    r.line = r.isSession && (o.item(atRow: row + 1) as? SideNode)?.kind == .session
    return r
  }

  /// 分段標題右邊系統的「隱藏／顯示」字太小，調大一點
  func outlineView(_ o: NSOutlineView, didAdd rowView: NSTableRowView, forRow row: Int) {
    func walk(_ v: NSView) {
      for s in v.subviews {
        if let b = s as? NSButton, b.identifier == NSOutlineView.showHideButtonIdentifier {
          b.font = .systemFont(ofSize: 12 * chatFontScale, weight: .medium)
        }
        walk(s)
      }
    }
    walk(rowView)
  }

  private func label(_ s: String, _ font: NSFont, _ color: NSColor = .labelColor) -> NSTextField {
    let t = NSTextField(labelWithString: s)
    t.font = font
    t.textColor = color
    t.lineBreakMode = .byTruncatingTail
    t.translatesAutoresizingMaskIntoConstraints = false
    return t
  }

  func outlineView(_ o: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
    guard let n = item as? SideNode else { return nil }
    let v = NSTableCellView()
    switch n.kind {
    case .source:
      let icon = NSImageView()
      if let p = n.image, let img = NSImage(contentsOfFile: p) {
        icon.image = img
        icon.wantsLayer = true
        icon.layer?.cornerRadius = 3
        icon.layer?.masksToBounds = true
      } else if n.symbol.hasPrefix("logo:"), let img = Self.logo(String(n.symbol.dropFirst(5))) {
        icon.image = img
      } else {
        icon.image = NSImage(systemSymbolName: n.symbol, accessibilityDescription: nil)
        icon.contentTintColor = .secondaryLabelColor
      }
      icon.imageScaling = .scaleProportionallyUpOrDown
      icon.translatesAutoresizingMaskIntoConstraints = false
      let t = label(n.title, .systemFont(ofSize: 13 * chatFontScale, weight: .semibold), .secondaryLabelColor)
      for x in [icon, t] as [NSView] { v.addSubview(x) }
      // 不設成 v.textField：分段標題的字系統會強制改小
      NSLayoutConstraint.activate([
        icon.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 2),
        icon.centerYAnchor.constraint(equalTo: v.centerYAnchor, constant: 1),
        icon.widthAnchor.constraint(equalToConstant: 18),
        icon.heightAnchor.constraint(equalToConstant: 18),
        t.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 7),
        t.trailingAnchor.constraint(lessThanOrEqualTo: v.trailingAnchor, constant: -40),
        t.centerYAnchor.constraint(equalTo: v.centerYAnchor, constant: 1),
      ])
    case .group:
      let t = label(n.title, .systemFont(ofSize: 11 * chatFontScale, weight: .medium), .secondaryLabelColor)
      v.addSubview(t)
      NSLayoutConstraint.activate([
        t.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 10),
        t.trailingAnchor.constraint(lessThanOrEqualTo: v.trailingAnchor, constant: -8),
        t.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -3),
      ])
    case .session:
      let t = label(n.title, .systemFont(ofSize: 13 * chatFontScale, weight: .semibold))
      let d = label(n.date, .systemFont(ofSize: 11 * chatFontScale), .secondaryLabelColor)
      for x in [t, d] { v.addSubview(x) }
      v.textField = t
      NSLayoutConstraint.activate([
        t.topAnchor.constraint(equalTo: v.topAnchor, constant: 9),
        t.trailingAnchor.constraint(lessThanOrEqualTo: v.trailingAnchor, constant: -8),
        d.topAnchor.constraint(equalTo: t.bottomAnchor, constant: 3),
        d.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 10),
      ])
      // 釘選的：圖釘放在標題前面（跟 Siri 一樣）
      if n.pinned {
        let pin = NSImageView(image: NSImage(systemSymbolName: "pin.fill", accessibilityDescription: L("已釘選"))!)
        pin.contentTintColor = .labelColor
        pin.symbolConfiguration = .init(pointSize: 10, weight: .semibold)
        pin.translatesAutoresizingMaskIntoConstraints = false
        pin.setContentCompressionResistancePriority(.required, for: .horizontal)
        v.addSubview(pin)
        NSLayoutConstraint.activate([
          pin.widthAnchor.constraint(equalToConstant: 12),
          pin.heightAnchor.constraint(equalToConstant: 12),
          pin.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 10),
          pin.centerYAnchor.constraint(equalTo: t.centerYAnchor),
          t.leadingAnchor.constraint(equalTo: pin.trailingAnchor, constant: 4),
        ])
      } else {
        t.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 10).isActive = true
      }
    }
    return v
  }

  // ── 右鍵選單：來源換圖示、改名字 ──

  private var menuSource: SideNode?

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    let row = outline.clickedRow
    guard row >= 0, let n = outline.item(atRow: row) as? SideNode else { menuSource = nil; return }
    menuSource = n
    if n.kind == .session {
      for (t, a) in [(L("重新命名…"), #selector(renameSession)), (L("在新視窗中打開"), #selector(newWindow)), (n.pinned ? L("取消釘選") : L("釘選"), #selector(pin)), ("-", nil), (L("刪除…"), #selector(delete))] as [(String, Selector?)] {
        if t == "-" { menu.addItem(.separator()); continue }
        let it = NSMenuItem(title: t, action: a, keyEquivalent: "")
        it.target = self
        menu.addItem(it)
      }
      return
    }
    guard n.kind == .source else { return }
    var items: [(String, Selector?)] = [(L("在這裡開新對話"), #selector(newHere))]
    if n.remote { items.append((L("重新整理"), #selector(refresh))) }
    items += [("-", nil), (L("更換圖示…"), #selector(pickIcon)), (L("使用預設圖示"), #selector(resetIcon)), (L("重新命名…"), #selector(rename))]
    if n.removable { items += [("-", nil), (L("移除這個來源…"), #selector(removeSource))] }
    for (t, a) in items {
      if t == "-" { menu.addItem(.separator()); continue }
      let it = NSMenuItem(title: t, action: a, keyEquivalent: "")
      it.target = self
      it.isEnabled = t != L("使用預設圖示") || n.image != nil
      menu.addItem(it)
    }
  }

  @objc private func newHere() {
    guard let n = menuSource else { return }
    clear()
    send?("new", n.key)
  }

  @objc private func refresh() { send?("refresh", nil) }

  @objc private func removeSource() {
    guard let n = menuSource, let w = view.window else { return }
    let a = NSAlert()
    a.messageText = L("移除「\(n.title)」？")
    a.informativeText = L("只會從側欄移除，不會刪除那邊的對話紀錄。")
    a.addButton(withTitle: L("移除")).hasDestructiveAction = true
    a.addButton(withTitle: L("取消"))
    a.beginSheetModal(for: w) { [weak self] r in
      if r == .alertFirstButtonReturn { self?.send?("removeSource", n.key) }
    }
  }

  /// 問一個值（Dart 要的）；取消回傳 nil
  func askValue(_ title: String, _ value: String, _ result: @escaping FlutterResult) {
    guard let w = view.window else { return result(nil) }
    let a = NSAlert()
    a.messageText = title
    a.addButton(withTitle: L("好"))
    a.addButton(withTitle: L("取消"))
    let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
    f.stringValue = value
    a.accessoryView = f
    a.window.initialFirstResponder = f
    a.beginSheetModal(for: w) { r in
      result(r == .alertFirstButtonReturn ? f.stringValue.trimmingCharacters(in: .whitespaces) : nil)
    }
  }

  /// 多欄位的表單（系統的提示框＋輸入框）
  func form(_ title: String, _ info: String, _ fields: [(String, String, Bool)], _ done: @escaping ([String]) -> Void) {
    guard let w = view.window else { return }
    let a = NSAlert()
    a.messageText = title
    a.informativeText = info
    a.addButton(withTitle: L("新增"))
    a.addButton(withTitle: L("取消"))
    let stack = NSStackView()
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 6
    var inputs: [NSTextField] = []
    for (label, hint, secure) in fields {
      let l = NSTextField(labelWithString: label)
      l.font = .systemFont(ofSize: 11 * chatFontScale)
      l.textColor = .secondaryLabelColor
      let f: NSTextField = secure ? NSSecureTextField(frame: .zero) : NSTextField(frame: .zero)
      f.placeholderString = hint
      f.translatesAutoresizingMaskIntoConstraints = false
      f.widthAnchor.constraint(equalToConstant: 300).isActive = true
      stack.addArrangedSubview(l)
      stack.addArrangedSubview(f)
      inputs.append(f)
    }
    stack.frame = NSRect(x: 0, y: 0, width: 300, height: CGFloat(fields.count) * 46)
    a.accessoryView = stack
    a.window.initialFirstResponder = inputs.first
    a.beginSheetModal(for: w) { r in
      if r == .alertFirstButtonReturn { done(inputs.map { $0.stringValue.trimmingCharacters(in: .whitespaces) }) }
    }
  }

  @objc private func newWindow() {
    guard let n = menuSource else { return }
    send?("window", n.key)
  }

  @objc private func pin() {
    guard let n = menuSource else { return }
    send?("pin", ["id": n.key, "on": !n.pinned])
  }

  @objc private func renameSession() {
    guard let n = menuSource else { return }
    ask(L("重新命名對話"), n.title) { [weak self] s in self?.send?("retitleSession", ["id": n.key, "title": s]) }
  }

  @objc private func delete() {
    guard let n = menuSource, let w = view.window else { return }
    let a = NSAlert()
    a.messageText = L("刪除「\(n.title)」？")
    a.informativeText = L("對話紀錄會移到垃圾桶，需要時可以從垃圾桶救回來。")
    a.addButton(withTitle: L("刪除")).hasDestructiveAction = true
    a.addButton(withTitle: L("取消"))
    a.beginSheetModal(for: w) { [weak self] r in
      if r == .alertFirstButtonReturn { self?.send?("delete", n.key) }
    }
  }

  private func ask(_ title: String, _ value: String, _ done: @escaping (String) -> Void) {
    guard let w = view.window else { return }
    let a = NSAlert()
    a.messageText = title
    a.addButton(withTitle: L("好"))
    a.addButton(withTitle: L("取消"))
    let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
    f.stringValue = value
    a.accessoryView = f
    a.window.initialFirstResponder = f
    a.beginSheetModal(for: w) { r in
      let s = f.stringValue.trimmingCharacters(in: .whitespaces)
      if r == .alertFirstButtonReturn, !s.isEmpty { done(s) }
    }
  }

  @objc private func pickIcon() {
    guard let n = menuSource, let w = view.window else { return }
    let p = NSOpenPanel()
    p.allowedContentTypes = [.png, .jpeg, .tiff, .heic, .gif, .webP]
    p.message = L("選一張圖當「\(n.title)」的圖示")
    p.beginSheetModal(for: w) { [weak self] r in
      if r == .OK, let u = p.url { self?.send?("icon", ["source": n.key, "path": u.path]) }
    }
  }

  @objc private func resetIcon() {
    guard let n = menuSource else { return }
    send?("icon", ["source": n.key, "path": NSNull()])
  }

  @objc private func rename() {
    guard let n = menuSource else { return }
    ask(L("重新命名"), n.title) { [weak self] s in self?.send?("rename", ["source": n.key, "name": s]) }
  }
}


/// 側欄的一列：選到時是淡灰色圓角（跟 Siri 一樣，不用藍色），對話之間有細分隔線
final class SideRow: NSTableRowView {
  var isSession = false
  var line = false

  override func drawSelection(in dirtyRect: NSRect) {
    guard isSession else { return }
    let r = bounds.insetBy(dx: 6, dy: 1)
    NSColor.labelColor.withAlphaComponent(0.08).setFill()
    NSBezierPath(roundedRect: r, xRadius: 10, yRadius: 10).fill()
  }

  override var interiorBackgroundStyle: NSView.BackgroundStyle { .normal }

  override func drawBackground(in dirtyRect: NSRect) {
    super.drawBackground(in: dirtyRect)
    guard line, !isSelected else { return }
    NSColor.separatorColor.setFill()
    NSRect(x: 14, y: bounds.maxY - 1, width: bounds.width - 28, height: 1).fill()
  }
}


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


/// 語音輸入：用系統的語音辨識（不用打開「聽寫」）。邊說邊把文字傳給 Dart，再按一次停止。
final class Dictation {
  private let send: ([String: Any]) -> Void
  private let engine = AVAudioEngine()
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var on = false
  weak var window: NSWindow?
  /// 設定裡選的語言（空的＝跟系統）
  var lang = ""

  init(send: @escaping ([String: Any]) -> Void) { self.send = send }

  func toggle() { on ? stop() : start() }

  private func fail(_ msg: String) {
    stop()
    send(["error": msg])
  }

  /// 出問題時跳出系統的提示視窗；pane 有值時多一顆「打開系統設定」直接跳到那一頁
  private func alert(_ title: String, _ info: String, pane: String? = nil) {
    stop()
    send(["on": false])
    guard let w = window else { return send(["error": title]) }
    let a = NSAlert()
    a.messageText = title
    a.informativeText = info
    a.alertStyle = .warning
    if pane != nil { a.addButton(withTitle: L("打開系統設定")) }
    a.addButton(withTitle: pane == nil ? L("好") : L("取消"))
    a.beginSheetModal(for: w) { r in
      if let p = pane, r == .alertFirstButtonReturn,
         let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(p)") {
        NSWorkspace.shared.open(u)
      }
    }
  }

  private func start() {
    // 先看有沒有麥克風，沒有就直接說
    if AVCaptureDevice.default(for: .audio) == nil {
      return alert(L("找不到麥克風"), L("這台電腦沒有接麥克風。接上麥克風或有麥克風的耳機後再按一次。"))
    }
    switch SFSpeechRecognizer.authorizationStatus() {
    case .denied, .restricted:
      return alert(L("沒有語音辨識的權限"), L("請到「系統設定 → 隱私權與安全性 → 語音辨識」打開「筋斗雲」。"), pane: "Privacy_SpeechRecognition")
    default: break
    }
    SFSpeechRecognizer.requestAuthorization { st in
      DispatchQueue.main.async {
        guard st == .authorized else {
          return self.alert(L("沒有語音辨識的權限"), L("請到「系統設定 → 隱私權與安全性 → 語音辨識」打開「筋斗雲」。"), pane: "Privacy_SpeechRecognition")
        }
        AVCaptureDevice.requestAccess(for: .audio) { ok in
          DispatchQueue.main.async {
            ok ? self.begin() : self.alert(L("沒有麥克風的權限"), L("請到「系統設定 → 隱私權與安全性 → 麥克風」打開「筋斗雲」。"), pane: "Privacy_Microphone")
          }
        }
      }
    }
  }

  private func begin() {
    let pref = lang.isEmpty ? (Locale.preferredLanguages.first ?? "zh-TW") : lang
    let rec = SFSpeechRecognizer(locale: Locale(identifier: pref)) ?? SFSpeechRecognizer(locale: Locale(identifier: "zh-TW"))
    guard let rec = rec, rec.isAvailable else { return alert(L("現在不能用語音辨識"), L("可能是沒有網路，或這個語言不支援。")) }
    let req = SFSpeechAudioBufferRecognitionRequest()
    req.shouldReportPartialResults = true
    if rec.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
    request = req
    let input = engine.inputNode
    let fmt = input.outputFormat(forBus: 0)
    guard fmt.channelCount > 0 else { return alert(L("找不到麥克風"), L("這台電腦沒有接麥克風。接上麥克風或有麥克風的耳機後再按一次。")) }
    input.removeTap(onBus: 0)
    input.installTap(onBus: 0, bufferSize: 1024, format: fmt) { [weak req] buf, _ in req?.append(buf) }
    engine.prepare()
    do { try engine.start() } catch { return alert(L("麥克風打不開"), error.localizedDescription) }
    on = true
    send(["on": true])
    task = rec.recognitionTask(with: req) { [weak self] r, err in
      DispatchQueue.main.async {
        guard let self = self else { return }
        if let r = r {
          self.send(["text": r.bestTranscription.formattedString, "final": r.isFinal])
          if r.isFinal { self.stop() }
        } else if err != nil, self.on {
          self.stop()
        }
      }
    }
  }

  func stop() {
    guard on || task != nil else { return }
    on = false
    engine.stop()
    engine.inputNode.removeTap(onBus: 0)
    request?.endAudio()
    task?.finish()
    request = nil
    task = nil
    send(["on": false])
  }
}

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


/// 快速提問下面的接點擊視窗：不能變成作用中的視窗（不然快速提問會失去焦點）
final class QuickScrim: NSWindow {
  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }
}

final class ScrimView: NSView {
  var onDown: (() -> Void)?
  override func mouseDown(with event: NSEvent) { onDown?() }
  override func rightMouseDown(with event: NSEvent) { onDown?() }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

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

/// 工具列按鈕的果凍效果：macOS 26 系統的玻璃按鈕按下去沒有動畫（27 才有），
/// 這裡在按下時找到那顆按鈕外面的玻璃膠囊，整顆用彈簧放大、跟著滑鼠稍微拉過去、放開彈回來。
/// 只動圖層的 transform，按鈕本身的行為（點擊、選單）完全不變。
final class ToolbarJelly {
  static let shared = ToolbarJelly()
  private var monitor: Any?
  private var icon: NSView?
  private var platters: [(NSView, NSRect)] = []
  private var start = NSPoint.zero
  private weak var window: NSWindow?
  // 彈簧：大小、位移的目前值、速度、目標
  private var sv: CGFloat = 1, sVel: CGFloat = 0, sTo: CGFloat = 1
  private var ox: CGFloat = 0, oy: CGFloat = 0, oxVel: CGFloat = 0, oyVel: CGFloat = 0, oxTo: CGFloat = 0, oyTo: CGFloat = 0
  private var stiff: CGFloat = 420, damp: CGFloat = 18
  private var timer: Timer?

  func install(on w: NSWindow) {
    window = w
    // 開發用：KINTOUN_JELLY_TEST=x,y（視窗座標，左下原點）打開 6 秒後模擬按住那裡 2 秒、往右拖再放開
    if let t = ProcessInfo.processInfo.environment["KINTOUN_JELLY_TEST"] {
      let n = t.split(separator: ",").compactMap { Double($0) }
      if n.count == 2 {
        let p = NSPoint(x: n[0], y: n[1])
        func ev(_ type: NSEvent.EventType, _ q: NSPoint) -> NSEvent? {
          NSEvent.mouseEvent(with: type, location: q, modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { if let e = ev(.leftMouseDown, p) { self.handle(e) } }
        for i in 1...10 {
          DispatchQueue.main.asyncAfter(deadline: .now() + 6.6 + Double(i) * 0.05) { if let e = ev(.leftMouseDragged, NSPoint(x: p.x + Double(i) * 4, y: p.y)) { self.handle(e) } }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { if let e = ev(.leftMouseUp, NSPoint(x: p.x + 40, y: p.y)) { self.handle(e) } }
      }
    }
    guard monitor == nil else { return }
    monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] e in
      self?.handle(e)
      return e
    }
  }

  private func handle(_ e: NSEvent) {
    guard let w = window, e.window === w else { return }
    switch e.type {
    case .leftMouseDown:
      guard let frame = w.contentView?.superview, let hit = frame.hitTest(frame.convert(e.locationInWindow, from: nil)),
            let capsule = capsule(of: hit) else { return }
      finish()
      icon = capsule
      capsule.wantsLayer = true
      // 圖示後面的玻璃底座（NSToolbarPlatterView）放在另一層，系統照它的大小位置重畫玻璃：要直接改它的 frame
      platters = platters(behind: capsule, in: frame).map { ($0, $0.frame) }
      start = e.locationInWindow
      go(scale: 1.16, x: 0, y: 0, stiffness: 420, damping: 18) // 按下：很快長大、稍微超過
    case .leftMouseDragged:
      guard icon != nil else { return }
      // 跟著滑鼠拉過去一點點（越拉越難拉）
      let dx = e.locationInWindow.x - start.x, dy = e.locationInWindow.y - start.y
      go(scale: 1.16, x: max(-8, min(8, dx * 0.18)), y: max(-5, min(5, dy * 0.18)), stiffness: 600, damping: 40)
    case .leftMouseUp:
      guard icon != nil else { return }
      go(scale: 1, x: 0, y: 0, stiffness: 300, damping: 11) // 放開：彈回來、晃一下
    default: break
    }
  }

  private func go(scale: CGFloat, x: CGFloat, y: CGFloat, stiffness: CGFloat, damping: CGFloat) {
    sTo = scale; oxTo = x; oyTo = y; stiff = stiffness; damp = damping
    guard timer == nil else { return }
    var last = CACurrentMediaTime()
    timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 120, repeats: true) { [weak self] _ in
      guard let self else { return }
      let now = CACurrentMediaTime()
      var dt = CGFloat(now - last)
      last = now
      dt = min(dt, 1.0 / 30)
      func step(_ v: inout CGFloat, _ vel: inout CGFloat, _ to: CGFloat) {
        let a = -self.stiff * (v - to) - self.damp * vel
        vel += a * dt
        v += vel * dt
      }
      // 按鈕、選單自己處理滑鼠時，放開的事件不會經過這裡（例如「⋯」一按就跳選單）：
      // 每一格自己看滑鼠是不是已經放開，放開了就回彈，不然會一直卡在放大、計時器也停不下來
      if self.sTo != 1, NSEvent.pressedMouseButtons & 1 == 0 {
        self.sTo = 1; self.oxTo = 0; self.oyTo = 0; self.stiff = 300; self.damp = 11
      }
      step(&self.sv, &self.sVel, self.sTo)
      step(&self.ox, &self.oxVel, self.oxTo)
      step(&self.oy, &self.oyVel, self.oyTo)
      self.apply()
      let rest = abs(self.sv - self.sTo) < 0.001 && abs(self.sVel) < 0.01 && abs(self.ox - self.oxTo) < 0.05 && abs(self.oy - self.oyTo) < 0.05
      if rest && self.sTo == 1 && self.oxTo == 0 { self.finish() }
    }
    RunLoop.main.add(timer!, forMode: .eventTracking) // 按住滑鼠時（選單、拖動）也要繼續跑
  }

  private func apply() {
    if let v = icon, let layer = v.layer {
      let b = layer.bounds
      var t = CATransform3DMakeTranslation(b.midX + ox, b.midY + oy, 0)
      t = CATransform3DScale(t, sv, sv, 1)
      t = CATransform3DTranslate(t, -b.midX, -b.midY, 0)
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      layer.transform = t
      CATransaction.commit()
    }
    for (p, f) in platters {
      let w = f.width * sv, h = f.height * sv
      p.frame = NSRect(x: f.midX - w / 2 + ox, y: f.midY - h / 2 + oy, width: w, height: h)
    }
  }

  /// 彈完了：全部放回原本的樣子
  private func finish() {
    timer?.invalidate()
    timer = nil
    sv = 1; sVel = 0; ox = 0; oy = 0; oxVel = 0; oyVel = 0
    apply()
    icon?.layer?.transform = CATransform3DIdentity
    // 底座放回按下時的位置，再請工具列重新排一次（彈的途中工具列可能換過位置，例如收合側欄）
    for (p, f) in platters {
      p.frame = f
      p.superview?.needsLayout = true
    }
    window?.contentView?.superview?.needsLayout = true
    icon = nil
    platters = []
  }

  /// 被按到的是按鈕的話，往上找到包著它的玻璃膠囊（找不到就用按鈕本身）
  private func capsule(of hit: NSView) -> NSView? {
    var v: NSView? = hit
    while let cur = v {
      let n = NSStringFromClass(type(of: cur))
      if cur is NSTextField { return nil } // 搜尋框、標題不用
      // 系統的工具列項目（裡面是玻璃膠囊＋圖示）：整個一起彈
      if n.contains("ToolbarItemViewer") {
        return contains(cur) { $0 is NSTextField } ? nil : cur
      }
      if n.contains("ToolbarView") || n.contains("ThemeFrame") { return nil }
      v = cur.superview
    }
    return nil
  }

  /// 跟這個工具列項目重疊的玻璃底座
  private func platters(behind item: NSView, in root: NSView) -> [NSView] {
    let r = item.convert(item.bounds, to: root).insetBy(dx: 2, dy: 2)
    var out: [NSView] = []
    func walk(_ v: NSView) {
      if NSStringFromClass(type(of: v)).contains("PlatterView") {
        let f = v.convert(v.bounds, to: root)
        if f.intersects(r) && f.width < r.width + 40 { out.append(v) }
        return
      }
      v.subviews.forEach(walk)
    }
    walk(root)
    return out
  }

  private func contains(_ v: NSView, _ f: (NSView) -> Bool) -> Bool {
    f(v) || v.subviews.contains { contains($0, f) }
  }


}
