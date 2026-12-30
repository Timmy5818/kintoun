// 視窗本身：大小、標題、拉動、叫到最前面。實作在 macos/Runner 與 windows/runner 裡。
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'i18n.dart';
import 'model.dart';

class Win {
  static const _ch = MethodChannel('goku/win');
  static const main = Size(980, 700);

  static double get zoom => (model.c['scale'] as num? ?? 100) / 100;

  static String get name => tr('設定');

  /// 第一次拿到資料：決定大小、標題，然後才顯示（避免閃一下空白）
  static Future<void> setup() async {
    final z = zoom;
    await _ch.invokeMethod('setup', {
      'title': name,
      'w': main.width * math.max(1, z),
      'h': main.height * math.max(1, z),
      'minW': math.min(main.width, 720) * math.min(z, 1.4),
      'minH': 480.0,
      'zoom': z,
    });
  }

  /// 放大時視窗跟著變大，內容才不會擠成一團；但不超過螢幕
  static Future<void> fit() async {
    final z = zoom;
    await _ch.invokeMethod('fit', {
      'w': main.width * math.max(1, z),
      'h': main.height * math.max(1, z),
      'minW': math.min(main.width, 720) * math.min(z, 1.4),
      'minH': 480.0,
      'zoom': z,
    });
  }

  /// macOS：開著小視窗時藏起主視窗的紅黃綠（小視窗有自己的）
  static Future<void> lights(bool show) async {
    if (Platform.isMacOS) await _ch.invokeMethod('lights', {'show': show});
  }

  static Future<void> title() => _ch.invokeMethod('title', {'title': name});
  static String _look = '';
  /// macOS 的系統元件（開關、選單、紅黃綠）跟著「外觀」選的深淺：system／light／dark
  static void appearance(String t) {
    if (!model.mac || t == _look) return;
    _look = t;
    _ch.invokeMethod('appearance', t);
  }
  static Future<void> focus() => _ch.invokeMethod('focus');

  /// 系統裝的字體（macOS 問系統；Windows 給常見的幾個）
  static List<String>? _fonts;
  static Future<List<String>> fonts() async {
    if (_fonts != null) return _fonts!;
    if (Platform.isMacOS) {
      _fonts = List<String>.from(await _ch.invokeMethod('fonts') as List? ?? []);
    } else {
      _fonts = const ['Segoe UI', 'Microsoft JhengHei UI', 'Yu Gothic UI', 'Meiryo UI', 'Arial', 'Calibri', 'Consolas', 'Cascadia Code', 'Cascadia Mono', 'Courier New'];
    }
    return _fonts!;
  }

  /// 上方選單列（macOS）：整份交給系統；點了的 id 送回 onMenu
  static Future<void> menu(List<Map<String, dynamic>> spec) => _ch.invokeMethod('menu', spec);
  static void onMenu(void Function(String id) f) => _ch.setMethodCallHandler((c) async {
        if (c.method == 'menu') f('${c.arguments}');
      });

  /// 標題列是自己畫的（macOS 藏起來了、Windows 拿掉了），按住空白處可以拉動視窗
  static Future<void> drag() => _ch.invokeMethod('drag');

  /// Windows：按兩下標題列放到最大／還原
  static Future<void> toggleMax() => _ch.invokeMethod('max');
}
