import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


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
    window.title = L("Kumohane AI")
    window.toolbarStyle = .unified
    let tb = NSToolbar(identifier: "chat")
    tb.delegate = self
    tb.displayMode = .iconOnly
    tb.allowsUserCustomization = false
    // 標題放在 ＋ 和搜尋框中間（不用系統的「置中」，那是對整個右邊置中，右邊有搜尋框時看起來偏右）
    if !flutterOnly { window.toolbar = tb }
    if !flutterOnly && !liteUI { ToolbarJelly.shared.install(on: window) }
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

  /// 有回答了：視窗搬到螢幕中間偏上（跟 Siri 一樣）
  private func quickToScreen() {
    guard let w = window, let scr = w.screen ?? NSScreen.main else { return }
    let vis = scr.visibleFrame, size = w.frame.size
    // 面板在畫布正中間（上下各留 (畫布高−600)/2）；面板頂端放在螢幕上面 1/10 的地方
    let pad = (size.height - 600) / 2
    var o = NSPoint(x: vis.midX - size.width / 2, y: vis.maxY - max(24, vis.height * 0.1) + pad - size.height)
    o.x = min(max(o.x, vis.minX), vis.maxX - size.width)
    o.y = min(max(o.y, vis.minY - pad + 8), vis.maxY - size.height + pad - 8)
    quickAnchor = "center"
    // 一次搬過去、不用系統動畫：動畫途中 Flutter 邊畫邊移動，畫圖引擎拿不到畫布會當掉
    //（2026-12-28 的當機報告）。搬家的動畫由 Dart 做：先收起來、搬好再彈出來
    w.setFrameOrigin(o)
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
    // 沒有選單時換成「設定」按鈕
    for it in tb.items where it.itemIdentifier == ID.gear {
      if #available(macOS 15.0, *) { it.isHidden = !picking }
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

  /// 設定選了霧面玻璃：工具列的按鈕不用 macOS 26 的玻璃，改用傳統有框的系統按鈕
  private let liteUI = ProcessInfo.processInfo.environment["KINTOUN_GLASS"] == "lite"

  /// 霧面模式的工具列按鈕：系統原本的有框按鈕（不是玻璃）。有選單的按下去從按鈕下面打開
  private func classicItem(_ id: NSToolbarItem.Identifier, _ image: NSImage?, _ label: String, action: Selector? = nil, menu: NSMenu? = nil) -> NSToolbarItem {
    let it = NSToolbarItem(itemIdentifier: id)
    let b = NSButton(image: image ?? NSImage(), target: self, action: menu == nil ? action : #selector(popItemMenu(_:)))
    b.isBordered = false
    b.contentTintColor = .secondaryLabelColor
    b.controlSize = .large
    b.imagePosition = .imageOnly
    b.toolTip = label
    b.menu = menu
    b.translatesAutoresizingMaskIntoConstraints = false
    b.widthAnchor.constraint(greaterThanOrEqualToConstant: 40).isActive = true
    it.view = b
    it.label = label
    it.isBordered = false
    return it
  }

  @objc private func popItemMenu(_ b: NSButton) {
    b.menu?.popUp(positioning: nil, at: NSPoint(x: 0, y: b.bounds.height + 4), in: b)
  }

  @objc private func toggleSide() {
    (window?.contentViewController as? NSSplitViewController)?.toggleSidebar(nil)
  }

  private enum ID {
    static let side = NSToolbarItem.Identifier("side")
    static let list = NSToolbarItem.Identifier("list")
    static let new = NSToolbarItem.Identifier("new")
    static let find = NSToolbarItem.Identifier("find")
    static let act = NSToolbarItem.Identifier("act")
    static let more = NSToolbarItem.Identifier("more")
    static let gear = NSToolbarItem.Identifier("gear")
    static let title = NSToolbarItem.Identifier("title")
  }

  func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
    let ids: [NSToolbarItem.Identifier] = [.flexibleSpace, liteUI ? ID.side : .toggleSidebar, ID.list, .sidebarTrackingSeparator, ID.new, .flexibleSpace, ID.title, .flexibleSpace, ID.find, ID.more]
    // macOS 14 以前不能藏工具列項目，選單一直都在，就不用這顆
    if #available(macOS 15.0, *) { return ids + [ID.gear] }
    return ids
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
    case ID.side:
      return classicItem(id, img("sidebar.left", L("側欄")), L("側欄"), action: #selector(toggleSide))
    case ID.list:
      if liteUI {
        let m = NSMenu()
        for (t, a) in [(L("新增 SSH 來源…"), #selector(addSSH)), (L("新增 AI 網址…"), #selector(addAPI)), (L("新增 ACP 指令…"), #selector(addACP))] {
          let x = NSMenuItem(title: t, action: a, keyEquivalent: "")
          x.target = self
          m.addItem(x)
        }
        return classicItem(id, img("plus.rectangle.on.folder", L("新增來源")), L("來源"), menu: m)
      }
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
      if liteUI { return classicItem(id, img("plus", L("新對話")), L("新對話"), action: #selector(newChat)) }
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
    case ID.gear:
      if liteUI {
        let it = classicItem(id, img("gearshape", L("設定")), L("設定"), action: #selector(openSettings))
        if #available(macOS 15.0, *) { it.isHidden = true }
        return it
      }
      let it = NSToolbarItem(itemIdentifier: id)
      it.target = self
      it.action = #selector(openSettings)
      it.image = img("gearshape", L("設定"))
      it.label = L("設定")
      it.isBordered = true
      if #available(macOS 15.0, *) { it.isHidden = true }
      return it
    case ID.act:
      if liteUI { return classicItem(id, img("trash", L("刪除")), L("刪除"), action: #selector(askDelete)) }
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
      if liteUI { return classicItem(id, img("ellipsis", L("更多")), L("更多"), menu: m) }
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
