import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kintoun_settings/glass.dart';
import 'package:kintoun_settings/glass_menu.dart';

final navKey = GlobalKey<NavigatorState>();

void main() {
  // macOS 平常叫系統原生的選單，測試裡沒有；這裡測的是自己畫的那個
  setUp(() => nativeMenuChannel = null);
  testWidgets('從 navigatorKey 的 context 打開選單（聊天視窗的做法）', (t) async {
    String? got;
    await t.pumpWidget(MaterialApp(
      navigatorKey: navKey,
      builder: (context, child) => RepaintBoundary(child: child!),
      home: Scaffold(
        body: Center(
          child: GlassTap(
            dark: false,
            tip: '更多',
            height: 32,
            width: 32,
            onTap: (_) async {
              got = await showGlassMenu<String>(
                context: navKey.currentContext!,
                anchor: const Rect.fromLTWH(10, 10, 1, 1),
                dark: false,
                items: const [GlassMenuItem('a', 'Git 面板'), GlassMenuItem.divider(), GlassMenuItem('b', '設定…')],
              );
            },
            child: const Icon(Icons.more_horiz),
          ),
        ),
      ),
    ));
    await t.tap(find.byIcon(Icons.more_horiz));
    await t.pumpAndSettle();
    expect(find.text('Git 面板'), findsOneWidget);
    await t.tap(find.text('設定…'));
    await t.pumpAndSettle();
    expect(got, 'b');
  });
}
