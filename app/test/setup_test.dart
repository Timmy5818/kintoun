// 安裝畫面：21 種語言、每一頁都放得下。要有 Windows 的字型才量得準，其他系統跳過。
// SETUP_OUT=資料夾 時把每一頁存成圖
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kintoun_settings/i18n.dart' as i18n;
import 'package:kintoun_settings/setup.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const art = '../packaging/setup';
  final all = jsonDecode(File('$art/texts.json').readAsStringSync()) as Map;

  test('每種語言的文字和圖都有', () {
    expect(all.keys.toSet(), {'zh', ...i18n.langs});
    for (final l in all.keys) {
      expect((all[l] as Map).keys.toSet(), (all['zh'] as Map).keys.toSet(), reason: l);
      expect(File('$art/pic-$l.webp').existsSync(), isTrue, reason: l);
    }
  });

  testWidgets('每一頁都放得下', skip: !Platform.isWindows, (tester) async {
    final out = Platform.environment['SETUP_OUT'];
    await tester.runAsync(() async {
      const f = {
        'Segoe UI Variable Text': ['SegUIVar.ttf'],
        'Segoe UI': ['segoeui.ttf', 'seguisb.ttf'],
        'Yu Gothic UI': ['YuGothM.ttc'],
        'Microsoft JhengHei UI': ['msjh.ttc'],
        'Microsoft YaHei UI': ['msyh.ttc'],
        'Malgun Gothic': ['malgun.ttf'],
        'Leelawadee UI': ['LeelawUI.ttf'],
        'Nirmala UI': ['Nirmala.ttc', 'Nirmala.ttf'],
        'Myanmar Text': ['mmrtext.ttf'],
        'Segoe Fluent Icons': ['SegoeIcons.ttf'],
      };
      for (final e in f.entries) {
        final l = FontLoader(e.key);
        for (final n in e.value) {
          final x = File('C:/Windows/Fonts/$n');
          if (x.existsSync()) l.addFont(x.readAsBytes().then(ByteData.sublistView));
        }
        await l.load();
      }
    });
    tester.view
      ..physicalSize = const Size(820, 592)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final l in all.keys) {
      i18n.lang = l as String;
      final pic = (await tester.runAsync(() async => decodeImageFromList(await File('$art/pic-$l.webp').readAsBytes())))!;
      for (var step = 0; step < 3; step++) {
        final key = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: SetupApp(key: ValueKey('$l$step'), t: Map<String, String>.from(all[l] as Map), dir: art, target: r'C:\Users\name\AppData\Local\Programs\KumohaneAI', pic: pic, step: step, pet: l != 'en', run: (_, _, _, _) async => true),
        ));
        // 讀檔要在真的時間裡跑，再多畫幾次讓圖出來
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 15)));
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull, reason: '$l 第 $step 頁');
        if (out != null) {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final d = await (await b.toImage()).toByteData(format: ui.ImageByteFormat.png);
            File('$out/$l-$step.png').writeAsBytesSync(d!.buffer.asUint8List());
          });
        }
      }
    }
  });
}
