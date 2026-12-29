import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kintoun_settings/glass.dart';

void main() {
  testWidgets('GlassIcon 點一下會呼叫 onTap', (t) async {
    var n = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: GlassIcon(dark: false, icon: Icons.add, tip: 'x', onTap: (_) => n++)))));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byType(GlassIcon), kind: PointerDeviceKind.mouse);
    await t.pump(const Duration(milliseconds: 500));
    expect(n, 1);
  });
  testWidgets('GlassSwitch 點一下會切換', (t) async {
    bool? v;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: GlassSwitch(value: false, active: Colors.blue, off: Colors.grey, onChanged: (x) => v = x)))));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byType(GlassSwitch), kind: PointerDeviceKind.mouse);
    await t.pump(const Duration(milliseconds: 800));
    expect(v, true);
  });
}
