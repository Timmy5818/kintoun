import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


// 快速提問下面看不見的接點擊視窗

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
