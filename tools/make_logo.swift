// 畫 Kumohane AI 的 LOGO（雲＋羽毛），輸出到 assets/brand/。要 macOS（CoreGraphics）。
// 用法：swift tools/make_logo.swift，接著跑 tools/make_icon.py 產生各種尺寸
import AppKit
import CoreImage

let S: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "assets/brand"
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
func ctx(_ w: Int, _ h: Int) -> CGContext {
  let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: CGFloat(w) / S, y: -CGFloat(h) / S) // y 往下、1024 座標
  return c
}
func col(_ h: UInt32, _ a: CGFloat = 1) -> CGColor {
  CGColor(srgbRed: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a)
}
func save(_ img: CGImage, _ path: String) {
  let r = NSBitmapImageRep(cgImage: img); try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}
func blur(_ img: CGImage, _ r: CGFloat) -> CGImage {
  let ci = CIImage(cgImage: img).clampedToExtent().applyingGaussianBlur(sigma: r)
  return CIContext().createCGImage(ci, from: CGRect(x: 0, y: 0, width: img.width, height: img.height))!
}
// 超橢圓（蘋果圖示的連續曲率圓角）
func squircle(_ inset: CGFloat = 0) -> CGPath {
  let p = CGMutablePath(); let a = 412 - inset, n: CGFloat = 5.0, c: CGFloat = 512
  for i in 0...720 {
    let t = CGFloat(i) / 720 * 2 * .pi
    let ct = cos(t), st = sin(t)
    let x = c + a * (ct < 0 ? -1 : 1) * pow(abs(ct), 2 / n), y = c + a * (st < 0 ? -1 : 1) * pow(abs(st), 2 / n)
    i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
  }
  p.closeSubpath(); return p
}
// 雲：三個圓＋平底
func cloud(dx: CGFloat = 0, dy: CGFloat = 0, k: CGFloat = 1) -> CGPath {
  let p = CGMutablePath()
  func c(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) { p.addEllipse(in: CGRect(x: 512 + (x - 512) * k + dx - r * k, y: 540 + (y - 540) * k + dy - r * k, width: 2 * r * k, height: 2 * r * k)) }
  c(372, 588, 84); c(500, 498, 138); c(642, 566, 104)
  p.addRoundedRect(in: CGRect(x: 512 + (300 - 512) * k + dx, y: 540 + (560 - 540) * k + dy, width: 446 * k, height: 110 * k), cornerWidth: 55 * k, cornerHeight: 55 * k)
  return p
}
// 羽毛：一條斜斜的羽軸＋右側幾道羽枝，從雲裡挖空
func feather(k: CGFloat = 1, w: CGFloat = 16) -> CGPath {
  func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: 512 + (x - 512) * k, y: 540 + (y - 540) * k) }
  let q = CGMutablePath()
  q.move(to: P(392, 640)); q.addQuadCurve(to: P(612, 430), control: P(470, 492))
  let barbs: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(497, 523, 600, 560), (544, 474, 640, 500)]
  for (x1, y1, x2, y2) in barbs { q.move(to: P(x1, y1)); q.addQuadCurve(to: P(x2, y2), control: P((x1 + x2) / 2 + 6, y1 + 8)) }
  return q.copy(strokingWithWidth: w * k, lineCap: .round, lineJoin: .round, miterLimit: 4)
}

// ---- 程式圖示 ----
let N = 1024
let c = ctx(N, N)
// 外陰影
c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: col(0x000000, 0.35))
c.addPath(squircle()); c.setFillColor(col(0x0B0F24)); c.fillPath(); c.restoreGState()
c.saveGState(); c.addPath(squircle()); c.clip()
// 底色：深夜藍 → 靛紫
let bg = CGGradient(colorsSpace: nil, colors: [col(0x0A1030), col(0x161447), col(0x23125A)] as CFArray, locations: [0, 0.55, 1])!
c.drawLinearGradient(bg, start: CGPoint(x: 200, y: 100), end: CGPoint(x: 824, y: 924), options: [])
// 光環：彩虹色的環，模糊後放在雲後面
let halo = ctx(N, N)
let hues: [UInt32] = [0x5AC8FA, 0x0A84FF, 0x7D7AFF, 0xBF5AF2, 0xFF375F, 0xFF9F0A, 0x64D2FF, 0x5AC8FA]
let segs = 240
for i in 0..<segs {
  let f = CGFloat(i) / CGFloat(segs), pos = f * CGFloat(hues.count - 1)
  let a = hues[Int(pos)], b = hues[min(Int(pos) + 1, hues.count - 1)], t = pos - floor(pos)
  func ch(_ s: UInt32) -> CGFloat { CGFloat(s & 255) }
  let r = ch(a >> 16) + (ch(b >> 16) - ch(a >> 16)) * t, g = ch(a >> 8) + (ch(b >> 8) - ch(a >> 8)) * t, bl = ch(a) + (ch(b) - ch(a)) * t
  halo.setStrokeColor(CGColor(srgbRed: r / 255, green: g / 255, blue: bl / 255, alpha: 1))
  halo.setLineWidth(46)
  let a0 = f * 2 * .pi - .pi / 2, a1 = a0 + 2 * .pi / CGFloat(segs) + 0.01
  halo.addArc(center: CGPoint(x: 512, y: 528), radius: 292, startAngle: a0, endAngle: a1, clockwise: false); halo.strokePath()
}
let haloImg = blur(halo.makeImage()!, 34)
c.saveGState(); c.translateBy(x: 0, y: 1024); c.scaleBy(x: 1, y: -1); c.setAlpha(0.85); c.draw(haloImg, in: CGRect(x: 0, y: 0, width: 1024, height: 1024)); c.restoreGState()
// 中間柔光
let glow = CGGradient(colorsSpace: nil, colors: [col(0x8FB8FF, 0.35), col(0x8FB8FF, 0)] as CFArray, locations: [0, 1])!
c.drawRadialGradient(glow, startCenter: CGPoint(x: 512, y: 540), startRadius: 0, endCenter: CGPoint(x: 512, y: 540), endRadius: 300, options: [])
// 雲的陰影
c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: col(0x05061A, 0.55))
c.addPath(cloud()); c.setFillColor(col(0xFFFFFF)); c.fillPath(); c.restoreGState()
// 雲本體：白到淡藍的漸層，挖掉羽毛
let cl = ctx(N, N)
cl.saveGState(); cl.addPath(cloud()); cl.clip()
let cg = CGGradient(colorsSpace: nil, colors: [col(0xFFFFFF), col(0xEAF0FF), col(0xC9D6FF)] as CFArray, locations: [0, 0.6, 1])!
cl.drawLinearGradient(cg, start: CGPoint(x: 512, y: 360), end: CGPoint(x: 512, y: 670), options: [])
cl.restoreGState()
cl.setBlendMode(.destinationOut); cl.addPath(feather()); cl.setFillColor(col(0x000000)); cl.fillPath()
c.saveGState(); c.translateBy(x: 0, y: 1024); c.scaleBy(x: 1, y: -1); c.draw(cl.makeImage()!, in: CGRect(x: 0, y: 0, width: 1024, height: 1024)); c.restoreGState()
// 頂部的玻璃反光
c.saveGState(); c.addPath(squircle()); c.clip()
let shine = CGGradient(colorsSpace: nil, colors: [col(0xFFFFFF, 0.16), col(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
c.drawLinearGradient(shine, start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 470), options: [])
c.restoreGState()
c.restoreGState()
// 邊緣細光
c.addPath(squircle(1)); c.setStrokeColor(col(0xFFFFFF, 0.14)); c.setLineWidth(3); c.strokePath()
save(c.makeImage()!, out + "/icon-1024.png")

// ---- 選單列／工作列：黑白 ----
for (name, color) in [("tray-black.png", col(0x000000)), ("tray-white.png", col(0xFFFFFF))] {
  let t = ctx(N, N)
  t.addPath(cloud(dy: -30, k: 1.85)); t.setFillColor(color); t.fillPath()
  t.translateBy(x: 0, y: -30); t.setBlendMode(.destinationOut); t.addPath(feather(k: 1.85, w: 34)); t.fillPath()
  save(t.makeImage()!, out + "/" + name)
}
print("ok")
