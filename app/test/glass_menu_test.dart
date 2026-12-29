import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kintoun_settings/glass_menu.dart';

void main() {
  // macOS 平常叫系統原生的選單，測試裡沒有；這裡測的是自己畫的那個
  setUp(() => nativeMenuChannel = null);
  Future<BuildContext> app(WidgetTester t) async {
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      ctx = c;
      return const SizedBox.expand();
    }))));
    return ctx;
  }

  List<GlassMenuItem<String>> items() => const [
        GlassMenuItem('a', '第一個', checked: true),
        GlassMenuItem.divider(),
        GlassMenuItem('b', '第二個'),
        GlassMenuItem('c', '不能選', enabled: false),
        GlassMenuItem('d', '刪除', danger: true),
      ];

  testWidgets('點選項回傳它的值', (t) async {
    final ctx = await app(t);
    final f = showGlassMenu<String>(context: ctx, anchor: const Rect.fromLTWH(20, 20, 100, 20), items: items(), dark: false);
    await t.pumpAndSettle();
    expect(find.text('第二個'), findsOneWidget);
    await t.tap(find.text('第二個'));
    await t.pumpAndSettle();
    expect(await f, 'b');
  });

  testWidgets('不能選的點了沒反應；點外面關掉回傳 null', (t) async {
    final ctx = await app(t);
    final f = showGlassMenu<String>(context: ctx, anchor: const Rect.fromLTWH(20, 20, 100, 20), items: items(), dark: true);
    await t.pumpAndSettle();
    await t.tap(find.text('不能選'));
    await t.pumpAndSettle();
    expect(find.text('第一個'), findsOneWidget); // 還開著
    await t.tapAt(const Offset(700, 500));
    await t.pumpAndSettle();
    expect(await f, isNull);
  });

  testWidgets('滑鼠移上去變藍底', (t) async {
    final ctx = await app(t);
    showGlassMenu<String>(context: ctx, anchor: const Rect.fromLTWH(20, 20, 100, 20), items: items(), dark: false);
    await t.pumpAndSettle();
    final g = await t.createGesture(kind: PointerDeviceKind.mouse);
    await g.addPointer(location: Offset.zero);
    await g.moveTo(t.getCenter(find.text('第二個')));
    await t.pump();
    final box = t.widget<Container>(find.ancestor(of: find.text('第二個'), matching: find.byType(Container)).first);
    expect((box.decoration as BoxDecoration).color, const Color(0xff0a7aff));
    expect(t.widget<Text>(find.text('第二個')).style!.color, Colors.white);
    await g.removePointer();
  });

  testWidgets('鍵盤上下選、Enter 確定，跳過分隔線和不能選的', (t) async {
    final ctx = await app(t);
    final f = showGlassMenu<String>(context: ctx, anchor: const Rect.fromLTWH(20, 20, 100, 20), items: items(), dark: false);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown); // 第一個
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown); // 第二個
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown); // 跳過不能選 → 刪除
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(await f, 'd');
  });

  testWidgets('Esc 關掉', (t) async {
    final ctx = await app(t);
    final f = showGlassMenu<String>(context: ctx, anchor: const Rect.fromLTWH(20, 20, 100, 20), items: items(), dark: false);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(await f, isNull);
  });

  testWidgets('下面放不下就往上開，不會超出視窗', (t) async {
    final ctx = await app(t);
    final size = t.view.physicalSize / t.view.devicePixelRatio;
    showGlassMenu<String>(context: ctx, anchor: Rect.fromLTWH(size.width - 30, size.height - 30, 20, 20), items: items(), dark: false);
    await t.pumpAndSettle();
    final r = t.getRect(find.byType(BackdropFilter).first);
    expect(r.right <= size.width - 7, isTrue);
    expect(r.bottom <= size.height - 7, isTrue);
  });

  testWidgets('對話框：按主要按鈕回傳值、取消回傳 null', (t) async {
    final ctx = await app(t);
    final c = TextEditingController(text: '舊名字');
    final f = showGlassDialog<String>(
      context: ctx,
      dark: false,
      title: '改名',
      body: (_) => glassField(c, dark: false),
      actions: [('取消', () => null, false, false), ('好', () => c.text, true, false)],
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '新名字');
    await t.tap(find.text('好'));
    await t.pumpAndSettle();
    expect(await f, '新名字');
  });
}
