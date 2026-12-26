import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kintoun_settings/ui.dart';

/// 分段按鈕：點哪段就選哪段，選到的膠囊會移過去；按鈕組（on 是 null）也會回報點了哪個
void main() {
  Widget host(int? on, ValueChanged<int> pick) => MaterialApp(home: Scaffold(body: Center(child: Seg(const ['A', 'BB', 'CCC'], on, pick))));

  testWidgets('點第三段會選第三段，膠囊跟著移過去', (t) async {
    int sel = 0;
    late StateSetter set;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: StatefulBuilder(builder: (c, s) {
        set = s;
        return Seg(const ['A', 'BB', 'CCC'], sel, (i) => set(() => sel = i));
      }))),
    ));
    await t.pump(const Duration(milliseconds: 300));
    final pill = find.byKey(const ValueKey('pill'));
    final before = t.getTopLeft(pill).dx;
    await t.tap(find.text('CCC'), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(sel, 2);
    expect(t.getTopLeft(pill).dx, greaterThan(before));
  });

  testWidgets('按鈕組（沒有選到的）點了會回報', (t) async {
    int? got;
    await t.pumpWidget(host(null, (i) => got = i));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('pill')), findsNothing);
    await t.tap(find.text('BB'), kind: PointerDeviceKind.mouse);
    await t.pumpAndSettle();
    expect(got, 1);
  });
}
