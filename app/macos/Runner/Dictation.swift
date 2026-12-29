import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers
import AVFoundation
import Speech


// 語音輸入（系統的語音辨識）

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
      return alert(L("沒有語音辨識的權限"), L("請到「系統設定 → 隱私權與安全性 → 語音辨識」打開「Kumohane AI」。"), pane: "Privacy_SpeechRecognition")
    default: break
    }
    SFSpeechRecognizer.requestAuthorization { st in
      DispatchQueue.main.async {
        guard st == .authorized else {
          return self.alert(L("沒有語音辨識的權限"), L("請到「系統設定 → 隱私權與安全性 → 語音辨識」打開「Kumohane AI」。"), pane: "Privacy_SpeechRecognition")
        }
        AVCaptureDevice.requestAccess(for: .audio) { ok in
          DispatchQueue.main.async {
            ok ? self.begin() : self.alert(L("沒有麥克風的權限"), L("請到「系統設定 → 隱私權與安全性 → 麥克風」打開「Kumohane AI」。"), pane: "Privacy_Microphone")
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
