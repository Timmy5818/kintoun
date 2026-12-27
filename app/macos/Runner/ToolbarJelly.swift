import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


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
