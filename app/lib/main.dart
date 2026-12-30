// 設定視窗的畫面。資料、檢查、存檔都在 Rust 的管家那邊（src/settings_window.rs），
// 這裡只負責顯示，以及把你的操作傳回去。
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'bridge.dart';
import 'glass.dart';
import 'chat.dart';
import 'clock.dart';
import 'i18n.dart';
import 'model.dart';
import 'setup.dart';
import 'shell.dart';
import 'settings_chat.dart';
import 'win_frame.dart';
import 'shot.dart';
import 'ui.dart';
import 'win.dart';

Future<void> main() async {
  ClockBinding.ensureInitialized(); // 自己的計時（macOS 聊天視窗的動畫才會動）
  await initGlass();
  // 解碼好的圖最多留 24 MB（預設 100 MB）；人物都已經縮成顯示大小，夠用了
  PaintingBinding.instance.imageCache
    ..maximumSize = 60
    ..maximumSizeBytes = 24 << 20;
  // 顯示卡那邊的暫存也設上限（預設會留到幾百 MB）；設定畫面不需要那麼多
  SystemChannels.skia.invokeMethod('Skia.setResourceCacheMaxBytes', 16 << 20);
  // 聊天視窗（kintoun --chat 打開的）
  await loadI18n();
  if (Platform.environment['KINTOUN_UI'] == 'chat') {
    model.init = {'mac': Platform.isMacOS};
    startChat();
    chatShots();
    pressTest();
    tickTest();
    return runApp(const ChatApp());
  }
  // 快速提問（點桌面寵物跳出來的半透明小視窗）
  if (Platform.environment['KINTOUN_UI'] == 'quick') {
    trace('main quick');
    model.init = {'mac': Platform.isMacOS};
    startChat();
    trace('startChat done');
    chatShots();
    return runApp(const QuickApp());
  }
  // 安裝檔的畫面（Windows）
  if (Platform.environment['KINTOUN_UI'] == 'setup') return startSetup();
  tickTest();
  pressTest();
  Bridge.on('init', (a) {
    model.init = Map<String, dynamic>.from(a)..['mac'] = Platform.isMacOS;
    model.data(a, force: true);
    model.status(a['status']);
    model.ready = true;
    shell.goArea('${a['area'] ?? ''}', first: true);
    shell.begin(a['start'] ?? ''); // 放在後面：指定的頁面才不會被 goArea 蓋掉
    winFrameInit();
    Win.setup();
    if (Platform.isMacOS) {
      Win.onMenu(settingsMenuAction);
      model.addListener(settingsMenu);
      settingsMenu();
    }
    autoShots();
  });
  // 開發用：KINTOUN_SET_SHOT=資料夾 時每 3 秒把設定視窗存成 s000.png…（實機測試用）
  chatShots(env: 'KINTOUN_SET_SHOT', prefix: 's', key: shotKey);
  Bridge.on('onData', (d) {
    final z = model.c['scale'], l = lang;
    model.data(d);
    if (z != model.c['scale']) Win.fit();
    if (l != lang) Win.title();
  });
  Bridge.on('onStatus', (s) => shell.onStatus(s));
  Bridge.on('onResult', (o) => shell.onResult(o));
  Bridge.on('onBusy', (b) => shell.onBusy(b == true));
  Bridge.on('onUpdate', (r) => shell.onUpdate(r));
  Bridge.on('onUninstall', (e) => shell.onUninstall('$e'));
  Bridge.on('focus', (_) => Win.focus());
  Bridge.on('area', (a) => shell.goArea('$a', first: true));
  Bridge.on('chatPrefs', (a) => chatPrefs.take(a));
  Bridge.on('quickList', (a) => quickList.value = Map.from(a as Map));
  Bridge.on('authStatus', (a) => authState.take(a));
  Bridge.start();
  Bridge.send({'cmd': 'ready'});
  runApp(const Root());
}

class Root extends StatelessWidget {
  const Root({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          if (!model.ready) return const SizedBox();
          final scheme = '${model.c['chat_scheme'] ?? ''}', theme = '${model.c['chat_theme'] ?? 'system'}';
          p = Pal.pick(scheme, theme, MediaQuery.platformBrightnessOf(context) == Brightness.dark);
          Win.appearance(p.sc == null ? theme : (p.dark ? 'dark' : 'light'));
          final z = (model.c['scale'] as num? ?? 100) / 100;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              brightness: p.dark ? Brightness.dark : Brightness.light,
              scaffoldBackgroundColor: Colors.transparent, // 底色在 Shell；視窗圓角外面要透明
              fontFamily: baseFont,
              fontFamilyFallback: fonts,
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              hoverColor: Colors.transparent,
              textSelectionTheme: TextSelectionThemeData(selectionColor: p.blue.withValues(alpha: .3), cursorColor: p.blue),
            ),
            // 畫面不是網頁：沒有重新整理，Esc 交給小視窗關閉
            shortcuts: {
              ...WidgetsApp.defaultShortcuts,
              const SingleActivator(LogicalKeyboardKey.escape): const DoNothingAndStopPropagationIntent(),
            },
            builder: (context, child) => RepaintBoundary(
              key: shotKey,
              child: WinRound(line: p.edge, child: Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: Zoom(z, child!))),
            ),
            home: const Shell(),
          );
        },
      );
}

/// 介面縮放：整個畫面等比例放大，跟原本網頁的縮放一樣
class Zoom extends StatelessWidget {
  final double z;
  final Widget child;
  const Zoom(this.z, this.child, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, b) {
        final w = b.maxWidth / z, h = b.maxHeight / z;
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(size: Size(w, h), padding: mq.padding / z),
          child: FittedBox(fit: BoxFit.fill, alignment: Alignment.topLeft, child: SizedBox(width: w, height: h, child: child)),
        );
      });
}
