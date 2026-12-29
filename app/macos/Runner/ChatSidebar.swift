import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


// 聊天視窗的系統側欄（對話清單）、介面文字的翻譯 L()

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
  var busy = false
  var removable = false
  var remote = false
  var children: [SideNode] = []
  init(_ kind: Kind, key: String, title: String, date: String = "", symbol: String = "", image: String? = nil) {
    self.kind = kind; self.key = key; self.title = title; self.date = date; self.symbol = symbol; self.image = image
  }
}

/// 正在跑的轉圈圈：跟 Flutter 的 `_SiriPaint` 同一個算法，改一邊時兩邊一起改
final class DotsView: NSView {
  private var timer: Timer?
  override var isFlipped: Bool { true }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    timer?.invalidate()
    timer = nil
    guard window != nil else { return }
    let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in self?.needsDisplay = true }
    RunLoop.main.add(t, forMode: .common)
    timer = t
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let g = NSGraphicsContext.current?.cgContext else { return }
    let tau = 2 * Double.pi, sec = ProcessInfo.processInfo.systemUptime, u = Double(bounds.width)
    let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    for i in 0..<6 {
      let a = (sec / 8 + Double(i) / 6) * tau
      let k = 0.5 + 0.5 * cos(a - sec / 1.2 * tau)
      let r = u * (0.052 + 0.042 * k)
      let x = u / 2 + cos(a) * u * 0.36, y = u / 2 + sin(a) * u * 0.36
      g.saveGState()
      g.setShadow(offset: .zero, blur: r * 2.5, color: NSColor.labelColor.withAlphaComponent((dark ? 0.8 : 0.25) * k).cgColor)
      g.setFillColor(NSColor.labelColor.withAlphaComponent(0.7 + 0.3 * k).cgColor)
      g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
      g.restoreGState()
    }
  }
}

/// 左邊側欄：搜尋框＋依「來源」（本機 Claude Code、VPS、agy…）折疊的對話清單。
/// 來源可以按右鍵換圖示、改名字。
/// 介面語言：一開始看 -AppleLanguages（管家打開時給的），之後 Dart 會再送來
var uiLang: String = {
  let l = (UserDefaults.standard.stringArray(forKey: "AppleLanguages")?.first ?? "zh").lowercased()
  if l.hasPrefix("zh") { return l.contains("hans") || l.hasSuffix("-cn") ? "cn" : "zh" }
  let main = l.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? "en" // fil 是三個字母，不能只取兩碼
  return uiLangs.contains(main) ? main : "en"
}()

/// 除了繁體中文以外的語言，順序跟 i18n.json 每一列的譯文一樣
let uiLangs = ["ja", "en", "ko", "cn", "es", "ar", "th", "vi", "id", "ms", "fil", "km", "my", "hi", "fr", "bn", "pt", "ru", "ur", "de"]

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
    outline.target = self
    outline.doubleAction = #selector(openTwice)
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
        x.busy = r["busy"] == "1"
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
    opening?.cancel()
    let key = n.key
    // 用滑鼠點的：等一下看是不是連點兩下；用鍵盤選的直接換
    guard [.leftMouseDown, .leftMouseUp].contains(NSApp.currentEvent?.type) else {
      send?("select", key)
      return
    }
    let w = DispatchWorkItem { [weak self] in self?.send?("select", key) }
    opening = w
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: w)
  }

  private var opening: DispatchWorkItem?

  /// 連點兩下：用新視窗打開，這個視窗留在原本的對話（換對話會停掉正在跑的回答）
  @objc private func openTwice() {
    guard let n = outline.item(atRow: outline.clickedRow) as? SideNode, n.kind == .session else { return }
    opening?.cancel()
    send?("window", n.key)
    set(last.0, sel: last.1)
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
        t.trailingAnchor.constraint(lessThanOrEqualTo: v.trailingAnchor, constant: n.busy ? -32 : -8),
        d.topAnchor.constraint(equalTo: t.bottomAnchor, constant: 3),
        d.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 10),
      ])
      // 正在跑：右邊垂直置中轉圈圈
      if n.busy {
        let spin = DotsView()
        spin.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(spin)
        NSLayoutConstraint.activate([
          spin.widthAnchor.constraint(equalToConstant: 20),
          spin.heightAnchor.constraint(equalToConstant: 20),
          spin.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -6),
          spin.centerYAnchor.constraint(equalTo: v.centerYAnchor),
        ])
      }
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
