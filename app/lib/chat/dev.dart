part of '../chat.dart';

// 開發用的測試鉤子：量動畫計時、模擬按住、定時截圖（都要設環境變數才會動）

/// 開發用：KINTOUN_TICK_LOG=檔案 時，打開 8 秒後量一次動畫計時有沒有在走（寫進檔案）
Future<void> tickTest() async {
  final log = Platform.environment['KINTOUN_TICK_LOG'];
  if (log == null) return;
  await Future.delayed(const Duration(seconds: 8));
  var last = Duration.zero, mark = Duration.zero;
  var n = 0;
  final sw = Stopwatch()..start();
  final tk = Ticker((d) {
    if (sw.elapsedMilliseconds < 1500) {
      mark = d; // 前 1.5 秒讓計時判斷完，只算最後 1 秒
      return;
    }
    last = d - mark;
    n++;
  })..start();
  await Future.delayed(const Duration(milliseconds: 2500));
  tk.dispose();
  File(log).writeAsStringSync('ui=${Platform.environment['KINTOUN_UI']} ticks=$n last=$last impeller=${Platform.environment['KINTOUN_GLASS']} stuck=${ClockBinding.stuck}\n', mode: FileMode.append);
}

/// 開發用：KINTOUN_PRESS_AT=x,y（畫面座標）時，打開 6 秒後在那裡模擬滑鼠按住 2 秒再放開，
/// 拿來截圖看按鈕按住時的玻璃效果（測試工具沒有點擊權限時用）
Future<void> pressTest() async {
  final at = Platform.environment['KINTOUN_PRESS_AT'];
  if (at == null) return;
  final v = at.split(',').map(double.parse).toList();
  final pos = Offset(v[0], v[1]), end = Offset(v[0] + (v.length > 2 ? v[2] : 0), v[1]);
  await Future.delayed(const Duration(seconds: 6));
  final b = GestureBinding.instance;
  final log = Platform.environment['KINTOUN_PRESS_LOG'];
  if (log != null) {
    final r = HitTestResult();
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    RendererBinding.instance.hitTestInView(r, pos, view.viewId);
    File(log).writeAsStringSync('size=${view.physicalSize / view.devicePixelRatio}\n${r.path.map((e) => e.target.runtimeType).join('\n')}');
  }
  b.handlePointerEvent(PointerAddedEvent(position: pos, kind: PointerDeviceKind.mouse));
  b.handlePointerEvent(PointerHoverEvent(position: pos, kind: PointerDeviceKind.mouse));
  await Future.delayed(const Duration(milliseconds: 300));
  b.handlePointerEvent(PointerDownEvent(position: pos, kind: PointerDeviceKind.mouse, buttons: kPrimaryButton, pointer: 7));
  if (log != null) {
    // 這個視窗的動畫計時有沒有在走
    var last = Duration.zero;
    final tk = Ticker((d) => last = d)..start();
    await Future.delayed(const Duration(milliseconds: 500));
    tk.dispose();
    File(log).writeAsStringSync('\nticker after 500ms: $last life=${SchedulerBinding.instance.lifecycleState} frames=${SchedulerBinding.instance.framesEnabled}', mode: FileMode.append);
  }
  // 慢慢往旁邊拖（看果凍拉伸）
  for (var i = 1; i <= 20; i++) {
    await Future.delayed(const Duration(milliseconds: 50));
    final p = Offset.lerp(pos, end, i / 20)!;
    b.handlePointerEvent(PointerMoveEvent(position: p, kind: PointerDeviceKind.mouse, buttons: kPrimaryButton, pointer: 7));
  }
  await Future.delayed(const Duration(milliseconds: 1000));
  b.handlePointerEvent(PointerUpEvent(position: end, kind: PointerDeviceKind.mouse, pointer: 7));
}

Future<void> chatShots({String env = 'KINTOUN_CHAT_SHOT', String prefix = 'c', GlobalKey? key}) async {
  final dir = Platform.environment[env];
  if (dir == null) return;
  for (var i = 0;; i++) {
    await Future.delayed(const Duration(seconds: 3));
    for (var k = 0; k < 10; k++) {
      SchedulerBinding.instance.scheduleForcedFrame();
      await Future.delayed(const Duration(milliseconds: 50));
    }
    final b = (key ?? chatShotKey).currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) continue;
    final img = await b.toImage(pixelRatio: 1);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$prefix${i.toString().padLeft(3, '0')}.png').writeAsBytesSync(d!.buffer.asUint8List());
    File('$dir/$prefix${(i - 20).toString().padLeft(3, '0')}.png').delete().ignore(); // 只留最近 20 張
  }
}

/// 開發用（README 截圖，不用模擬滑鼠）：
/// KINTOUN_CHAT_NEW=1 打開後顯示「新對話」選 AI 的畫面；
/// KINTOUN_CHAT_SCROLL=像素 打開對話後從最下面往上捲那麼多。
void devScreenshotSetup(ScrollController scroll) {
  final env = Platform.environment;
  if (env['KINTOUN_CHAT_NEW'] == '1') {
    Future.delayed(const Duration(seconds: 2), () {
      chat.picking = true;
      Bridge.send({'cmd': 'new'});
    });
  }
  final px = double.tryParse(env['KINTOUN_CHAT_SCROLL'] ?? '');
  if (px != null) {
    Future.delayed(const Duration(seconds: 4), () {
      if (scroll.hasClients) scroll.jumpTo(px.clamp(0, scroll.position.maxScrollExtent));
    });
  }
}
