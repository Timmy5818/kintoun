// 蓋在設定視窗上面的小視窗：台詞、顯示時機、匯入角色、匯出與匯入。
import 'dart:math' as math;
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'bridge.dart';
import 'i18n.dart';
import 'model.dart';
import 'pages.dart' show Dashed;
import 'shell.dart';
import 'glass_menu.dart';
import 'ui.dart';

/// 有側欄的小視窗（台詞、顯示時機）的骨架
Widget sideLayout({required Widget side, required Widget title, required Widget work}) => Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        width: 216,
        margin: const EdgeInsets.fromLTRB(8, 8, 0, 8),
        padding: EdgeInsets.fromLTRB(10, isMac ? 52 : 14, 10, 12),
        decoration: BoxDecoration(
          color: p.side,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.sideEdge),
          boxShadow: [BoxShadow(color: Color(p.dark ? 0x59000000 : 0x1c000000), blurRadius: 14, offset: const Offset(0, 3))],
        ),
        child: side,
      ),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            height: 52,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(color: p.bar, border: Border(bottom: BorderSide(color: p.edge))),
            child: DefaultTextStyle(style: body.copyWith(fontSize: 15, fontWeight: FontWeight.w600), child: title),
          ),
          Expanded(child: work),
        ]),
      ),
    ]);

/// 沒有側欄的小視窗（匯入、備份）的標題列；Windows 用系統標題列，這裡就不顯示
Widget topBar(Widget title) => isMac
    ? Container(
        height: 56,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 90),
        decoration: BoxDecoration(color: p.bar, border: Border(bottom: BorderSide(color: p.edge))),
        child: DefaultTextStyle(style: body.copyWith(fontSize: 15, fontWeight: FontWeight.w600), child: title),
      )
    : const SizedBox();

/// 側欄裡的清單項目
Widget listItem({required bool on, required Widget title, required Widget sub, required VoidCallback tap, double? height}) => Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Tap(
        onTap: tap,
        child: Container(
          height: height,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(color: on ? p.sel : null, borderRadius: BorderRadius.circular(9)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            DefaultTextStyle(style: boldS.copyWith(height: 1.35), maxLines: 1, overflow: TextOverflow.ellipsis, child: title),
            DefaultTextStyle(style: dimS.copyWith(height: 1.35), maxLines: height == null ? null : 1, overflow: TextOverflow.ellipsis, child: sub),
          ]),
        ),
      ),
    );

// ───────────────────────── 顯示時機 ─────────────────────────

class WhenWin extends StatefulWidget {
  const WhenWin({super.key});
  @override
  State<WhenWin> createState() => _WhenWinState();
}

class _WhenWinState extends State<WhenWin> {
  late String cur = model.state(shell.arg) != null ? shell.arg : 'idle';
  final sc = ScrollController(), list = ScrollController();

  List get others => model.states.where((s) => s['key'] != cur).toList();
  Map? busyWith(Map o) {
    for (final x in others) {
      if ((x['when'] as List).contains('time') && (x['times'] as List).any((q) => clash(o, q))) return x;
    }
    return null;
  }

  /// 正在執行的程式，加上別的狀態已經選過的
  List<(String, String)> apps() {
    final m = <String, String>{for (final a in (model.st['apps'] as List? ?? [])) a[0] as String: a[1] as String};
    for (final s in model.states) {
      for (final a in s['apps'] as List) {
        m.putIfAbsent(a['id'], () => a['name']);
      }
    }
    final l = m.entries.map((e) => (e.key, e.value)).toList()..sort((a, b) => a.$2.toLowerCase().compareTo(b.$2.toLowerCase()));
    return l;
  }

  void put() => model.save();

  Widget num(String id, String unit, String label) {
    final pr = model.prof;
    return R([
      Expanded(child: t(label)),
      Field('${pr[id]}', (v) {}, width: 58, center: true, max: 3, onDone: (v) {
        final n = (int.tryParse(v.trim()) ?? 1).clamp(1, 999);
        if (n != pr[id]) {
          pr[id] = n;
          put();
        } else {
          model.changed();
        }
      }),
      t(unit),
    ]);
  }

  List<Widget> sub(String k) {
    final e = model.state(cur)!, pr = model.prof;
    if (k == 'app') {
      final chosen = e['apps'] as List;
      return [
        R([
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (chosen.isEmpty) t('還沒選程式，所以還不會出現'),
              Wrap(spacing: 5, runSpacing: 5, children: [
                for (var i = 0; i < chosen.length; i++)
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
                    decoration: BoxDecoration(color: p.btn, borderRadius: BorderRadius.circular(99)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(chosen[i]['name'], style: body.copyWith(fontSize: 12)),
                      Tap(
                        onTap: () {
                          chosen.removeAt(i);
                          put();
                        },
                        child: SizedBox(width: 20, height: 20, child: Center(child: Text('✕', style: body.copyWith(color: p.dim, fontSize: 11)))),
                      ),
                    ]),
                  ),
              ]),
            ]),
          ),
          Pick<String>([
            for (final (id, n) in apps().where((a) => !chosen.any((x) => x['id'] == a.$1)))
              () {
                final o = others.where((x) => (x['when'] as List).contains('app') && (x['apps'] as List).any((y) => y['id'] == id)).firstOrNull;
                return (id, o == null ? n : '$n (${model.nm(o['key'])})', o == null);
              }(),
          ], null, (id) {
            chosen.add({'id': id, 'name': apps().firstWhere((a) => a.$1 == id).$2});
            put();
          }, hint: tr('加入程式…')),
        ]),
        dimRow('清單只列出現在開著的程式。找不到的話，先打開它再回來選。'),
        R([
          Expanded(child: t('什麼時候算')),
          Seg(const ['開著就算', '正在用才算'], pr['front'] == true ? 1 : 0, (i) {
            pr['front'] = i == 1;
            put();
          }),
        ]),
      ];
    }
    if (k == 'time') {
      final times = e['times'] as List;
      return [
        for (var i = 0; i < times.length; i++)
          () {
            final o = times[i] as Map, b = busyWith(o);
            return Padding(
              padding: const EdgeInsets.fromLTRB(26, 7, 12, 7),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Row(children: [
                  const Spacer(),
                  Pick<int>([for (var n = 0; n < 3; n++) (n, tr(days[n]), true)], o['days'], (v) {
                    o['days'] = v;
                    put();
                  }),
                  const SizedBox(width: 11),
                  TimeBox(o['from'], (v) {
                    o['from'] = v;
                    put();
                  }),
                  const SizedBox(width: 11),
                  t('到'),
                  const SizedBox(width: 11),
                  TimeBox(o['to'], (v) {
                    o['to'] = v;
                    put();
                  }),
                  SizedBox(width: 40, child: Center(child: t((o['to'] as int) <= (o['from'] as int) ? '隔天' : '', style: dimS))),
                  Btn('移除', () {
                    times.removeAt(i);
                    put();
                  }),
                ]),
                if (b != null)
                  Text.rich(TextSpan(children: [TextSpan(text: tr('時間重疊，這段會顯示排在前面的狀態。重疊的是：')), TextSpan(text: model.nm(b['key']))]),
                      textAlign: TextAlign.right, style: body.copyWith(fontSize: 12, color: p.bad)),
              ]),
            );
          }(),
        R([
          Expanded(child: t(times.isEmpty ? '還沒設定時間，所以還不會出現' : '')),
          Btn('新增時段', () {
            times.add({'days': 0, 'from': 720, 'to': 780});
            put();
          }),
        ]),
      ];
    }
    if (k == 'away') return [num('away', '分鐘', '多久沒動滑鼠和鍵盤')];
    if (k == 'idle') return [num('idle', '分鐘', '多久沒用 AI')];
    if (k == 'done') return [num('done', '秒', '做完後顯示多久')];
    return [];
  }

  Widget row((String, String, List<String>, bool, bool) tg) {
    final (k, n, eg, ai, many) = tg;
    final s = model.state(cur)!;
    final on = (s['when'] as List).contains(k);
    final o = many ? null : others.where((x) => (x['when'] as List).contains(k)).firstOrNull;
    final no = ai && model.c['ai_on'] != true;
    final na = o != null || no;
    final subs = on && !na ? sub(k) : <Widget>[];
    final grey = na ? p.na : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      R([
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            t(n, style: boldS.copyWith(color: grey)),
            if (o != null && !no)
              Text('${tr('已經套用在')} ${model.nm(o['key'])}', style: dimS.copyWith(color: grey))
            else
              Text(eg.map(tr).join(semi), style: dimS.copyWith(color: grey)),
          ]),
        ),
        if (o != null && !no)
          Btn('${tr('前往')} ${model.nm(o['key'])}', () {
            setState(() => cur = o['key']);
            if (sc.hasClients) sc.jumpTo(0);
          }, raw: true),
        Opacity(
          opacity: na ? .45 : 1,
          child: Sw(on && !no, na
              ? null
              : (v) {
                  final w = s['when'] as List;
                  v ? w.add(k) : w.remove(k);
                  put();
                }),
        ),
      ]),
      if (subs.isNotEmpty)
        Container(
          decoration: BoxDecoration(color: p.sub, border: Border(top: BorderSide(color: p.edge, style: BorderStyle.solid))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final w in subs) w is R ? Padding(padding: const EdgeInsets.only(left: 14), child: w) : w,
          ]),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (model.state(cur) == null) cur = 'idle';
    final s = model.state(cur)!;
    final act = triggers.where((tg) => (s['when'] as List).contains(tg.$1) && live(tg.$1)).toList();
    return sideLayout(
      side: Scroll(
        controller: list,
        child: Column(children: [
          for (final x in model.states)
            listItem(
              on: x['key'] == cur,
              title: Text(model.nm(x['key'])),
              sub: Text(() {
                final a = (x['when'] as List).where((g) => live(g)).toList();
                return a.isNotEmpty ? names(a) : tr('只有手動指定時');
              }()),
              tap: () {
                setState(() => cur = x['key']);
                if (sc.hasClients) sc.jumpTo(0);
              },
            ),
        ]),
      ),
      title: Text('${tr('「')}${model.nm(cur)}${tr('」什麼時候顯示')}'),
      work: Scroll(
        controller: sc,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          h2('這些情境會顯示', first: true),
          Card2([
            if (act.isNotEmpty) bullets([for (final tg in act) for (final x in tg.$3) t(x)]) else dimRow('目前沒有設定，只有從選單手動指定時才會出現。'),
          ]),
          h2('不需要 AI'),
          Card2([for (final tg in triggers.where((x) => !x.$4)) row(tg)]),
          h2('需要 AI 連動'),
          Card2([
            if (model.c['ai_on'] != true) dimRow('AI 連動已關閉，這些不能選。要使用請到設定的「AI 連動」打開。'),
            for (final tg in triggers.where((x) => x.$4)) row(tg),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: t('「開啟某個程式」和「排程」可以用在好幾個狀態，但同一個程式、同一段時間只能給一個狀態。其他時機只能屬於一個狀態。', style: dimS),
          ),
        ]),
      ),
    );
  }
}

/// 時間輸入（24 小時制）
class TimeBox extends StatelessWidget {
  final int minutes;
  final ValueChanged<int> onChanged;
  const TimeBox(this.minutes, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) => Field(hm(minutes), (v) {}, width: 70, center: true, max: 5, onDone: (v) {
        final m = RegExp(r'^\s*(\d{1,2})\s*[:：]?\s*(\d{2})?\s*$').firstMatch(v);
        if (m == null) return model.changed();
        final h = int.parse(m[1]!).clamp(0, 23), mm = int.parse(m[2] ?? '0').clamp(0, 59);
        if (h * 60 + mm != minutes) onChanged(h * 60 + mm);
      });
}

// ───────────────────────── 台詞 ─────────────────────────

const maxChars = 120, maxLines = 6;
const colors = ['#1a1a1a', '#c0392b', '#d4680a', '#1f7a3d', '#1565c0', '#7b3fa0'];

List<(String, String)> get lineFonts => [
      ('', '系統預設'),
      ('song', '宋體／明體'),
      if (!isMac) ('kai', '楷體'),
      ('maru', '日文圓體'),
      ('mono', '等寬'),
    ];

List<String> fontFor(String f) => switch (f) {
      'song' => ['Songti TC', 'PMingLiU', 'MingLiU'],
      'kai' => ['DFKai-SB', 'Kaiti TC'],
      'maru' => ['Hiragino Maru Gothic ProN', 'Yu Gothic UI'],
      'mono' => ['Menlo', 'Consolas'],
      _ => ['PingFang TC', 'Microsoft JhengHei UI'],
    };

Color hexColor(String s) {
  final v = int.tryParse(s.replaceFirst('#', ''), radix: 16) ?? 0x1a1a1a;
  return Color(0xff000000 | v);
}

String hexOf(Color c) => '#${(c.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';

// 字數只算看得到的字，格式符號和假名不算（規則要和 src/text.rs 一致）
String plain(String t) => t
    .replaceAllMapped(RegExp(r'\{([^|{}]+)\|[^|{}]+\}'), (m) => m[1]!)
    .replaceAll(RegExp(r'^(#{1,3}|[-*]) ', multiLine: true), '')
    .replaceAll(RegExp(r'\*\*|~~|[*`]'), '');
int countChars(String t) => plain(t).replaceAll('\n', '').runes.length;

String? badLine(String t) {
  if (RegExp(r'!\[[^\]]*\]\(').hasMatch(t) || RegExp(r'<img', caseSensitive: false).hasMatch(t)) return '不支援圖片，請刪掉 ![…](…) 這段。';
  if (RegExp(r'^\s*\|.*\|', multiLine: true).hasMatch(t)) return '不支援表格，請改成清單。';
  if (t.contains('](')) return '不支援連結，請直接寫文字。';
  if (t.trim().isEmpty) return '還沒寫內容，這一句不會顯示。';
  if (countChars(t) > maxChars) return '超過 $maxChars 字，泡泡放不下。';
  if (t.split('\n').length > maxLines) return '最多 $maxLines 行。';
  return null;
}

/// 泡泡裡的一行：粗體、斜體、刪除線、行內程式碼、假名
List<InlineSpan> inline(String s, TextStyle base, bool kana) {
  final out = <InlineSpan>[];
  final re = RegExp(r'`([^`]+)`|\{([^|{}]+)\|([^|{}]+)\}|\*\*(.+?)\*\*|\*(?! )(.+?)\*|~~(.+?)~~');
  var at = 0;
  for (final m in re.allMatches(s)) {
    if (m.start > at) out.add(TextSpan(text: s.substring(at, m.start), style: base));
    if (m[1] != null) {
      out.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(color: const Color(0x0f000000), borderRadius: BorderRadius.circular(4)),
          child: Text(m[1]!, style: base),
        ),
      ));
    } else if (m[2] != null) {
      out.add(kana
          ? WidgetSpan(
              alignment: PlaceholderAlignment.bottom,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(m[3]!, style: base.copyWith(fontSize: (base.fontSize ?? 13) * .5, height: 1)),
                Text(m[2]!, style: base),
              ]),
            )
          : TextSpan(text: m[2], style: base));
    } else if (m[4] != null) {
      out.addAll(inline(m[4]!, base.copyWith(fontWeight: FontWeight.w700), kana));
    } else if (m[5] != null) {
      out.addAll(inline(m[5]!, base.copyWith(fontStyle: FontStyle.italic), kana));
    } else if (m[6] != null) {
      out.addAll(inline(m[6]!, base.copyWith(decoration: TextDecoration.lineThrough), kana));
    }
    at = m.end;
  }
  if (at < s.length) out.add(TextSpan(text: s.substring(at), style: base));
  return out;
}

Widget bubbleText(String text, TextStyle base, bool kana) => Column(mainAxisSize: MainAxisSize.min, children: [
      for (final l in text.split('\n'))
        if (RegExp(r'^#{1,3} ').hasMatch(l))
          Text.rich(TextSpan(children: inline(l.replaceFirst(RegExp(r'^#+ '), ''), base.copyWith(fontSize: (base.fontSize ?? 13) * 1.25, fontWeight: FontWeight.w700), kana)),
              textAlign: TextAlign.center)
        else if (RegExp(r'^[-*] ').hasMatch(l))
          Align(
            alignment: Alignment.centerLeft,
            child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('•  ', style: base),
              Flexible(child: Text.rich(TextSpan(children: inline(l.substring(2), base, kana)))),
            ]),
          )
        else
          Text.rich(TextSpan(children: l.isEmpty ? [TextSpan(text: ' ', style: base)] : inline(l, base, kana)), textAlign: TextAlign.center),
    ]);

class LinesWin extends StatefulWidget {
  const LinesWin({super.key});
  @override
  State<LinesWin> createState() => _LinesWinState();
}

class _LinesWinState extends State<LinesWin> {
  late String st = model.state(shell.arg) != null ? shell.arg : 'idle';
  int i = 0;
  final md = TextEditingController();
  final mdFocus = FocusNode();
  final list = ScrollController(), work = ScrollController();
  String applied = '';

  List get lines => model.state(st)!['lines'];
  Map? get cur => lines.isEmpty ? null : lines[i];
  bool get kana => model.c['kana'] == true;

  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    i = lines.isEmpty ? 0 : i.clamp(0, lines.length - 1);
    md.text = cur?['text'] ?? '';
  }

  void wrap(String a, [String? b]) {
    b ??= a;
    final sel = md.selection;
    final s = sel.isValid ? sel.start : md.text.length, e = sel.isValid ? sel.end : md.text.length;
    final ruby = b == '|かな}';
    var tx = md.text.substring(s, e);
    if (tx.isEmpty) tx = ruby ? '漢字' : '文字';
    md.text = md.text.replaceRange(s, e, '$a$tx$b');
    md.selection = ruby
        ? TextSelection(baseOffset: s + a.length + tx.length + 1, extentOffset: s + a.length + tx.length + b.length - 1)
        : TextSelection(baseOffset: s + a.length, extentOffset: s + a.length + tx.length);
    mdFocus.requestFocus();
    changed(md.text);
  }

  void prefix(String pre) {
    final pos = md.selection.isValid ? md.selection.start : 0;
    final s = pos == 0 ? 0 : md.text.lastIndexOf('\n', pos - 1) + 1;
    if (md.text.startsWith(pre, s)) {
      md.text = md.text.replaceRange(s, s + pre.length, '');
      md.selection = TextSelection.collapsed(offset: math.max(s, pos - pre.length));
    } else {
      md.text = md.text.replaceRange(s, s, pre);
      md.selection = TextSelection.collapsed(offset: pos + pre.length);
    }
    mdFocus.requestFocus();
    changed(md.text);
  }

  void changed(String v) {
    cur!['text'] = v;
    model.later();
  }

  Map newLine() => {'text': '', 'font': '', 'size': 13, 'color': '#1a1a1a'};

  @override
  Widget build(BuildContext context) {
    if (model.state(st) == null) st = 'idle';
    if (i >= lines.length && lines.isNotEmpty) load();
    final x = cur ?? newLine();
    final err = cur == null ? null : badLine(x['text']);
    final on = (x['text'] as String).trim().isNotEmpty;
    final n = countChars(x['text']);
    final hasRuby = RegExp(r'\{[^|{}]+\|[^|{}]+\}').hasMatch(x['text']);
    final note = kana
        ? '支援粗體、斜體、刪除線、標題、清單、行內程式碼、假名。不支援圖片、表格和連結。'
        : hasRuby
            ? '假名目前關閉，只會顯示漢字。要顯示請到設定的「一般」打開。'
            : '支援粗體、斜體、刪除線、標題、清單、行內程式碼。不支援圖片、表格和連結。';
    final ch = model.who(model.state(st)!['character']);
    final base = TextStyle(
      fontFamily: fontFor(x['font'])[0],
      fontFamilyFallback: [...fontFor(x['font']), ...fonts],
      fontSize: (x['size'] as num).toDouble(),
      height: 1.45,
      color: on ? hexColor(x['color']) : const Color(0xff8a8a90),
    );
    final off = cur == null;
    return sideLayout(
      side: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Pick<String>([for (final s in model.states) (s['key'] as String, model.nm(s['key']), true)], st, (v) {
          model.flush();
          setState(() {
            st = v;
            i = 0;
            load();
          });
        }, expand: true),
        const SizedBox(height: 10),
        Expanded(
          child: Scroll(
            controller: list,
            child: Column(children: [
              if (lines.isEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: t('這個狀態還沒有台詞，按下面的「＋」新增。', style: dimS)),
              for (var k = 0; k < lines.length; k++)
                () {
                  final tx = lines[k]['text'] as String, b = badLine(tx), pl = plain(tx).split('\n');
                  return listItem(
                    on: k == i,
                    height: 46,
                    title: Text(pl[0].isEmpty ? tr('（空白）') : pl[0]),
                    sub: b != null ? t('需要修改', style: dimS.copyWith(color: p.bad)) : Text(pl.length > 1 ? pl[1] : ' '),
                    tap: () {
                      model.flush();
                      setState(() {
                        i = k;
                        load();
                      });
                    },
                  );
                }(),
            ]),
          ),
        ),
        Container(
          padding: const EdgeInsets.only(top: 9),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.edge))),
          child: Row(children: [
            _tool('add', '新增台詞', lines.length >= 60 ? null : () {
              lines.add(newLine());
              setState(() {
                i = lines.length - 1;
                load();
              });
              model.save();
              mdFocus.requestFocus();
            }),
            _tool('copy', '複製這一句', off ? null : () {
              lines.insert(i + 1, Map.from(cur!));
              setState(() {
                i++;
                load();
              });
              model.save();
            }),
            const Spacer(),
            _tool('trash', '刪除這一句', off ? null : () {
              lines.removeAt(i);
              setState(load);
              model.save();
            }),
          ]),
        ),
      ]),
      title: Text('${tr('「')}${model.nm(st)}${tr('」的台詞')}'),
      work: Scroll(
        controller: work,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Card2(margin: EdgeInsets.zero, [
            Container(
              constraints: const BoxConstraints(minHeight: 176),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.stageA, p.stageB])),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(
                  child: CustomPaint(
                    painter: _Tail(),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 340),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xfff28c1a), width: 2), borderRadius: BorderRadius.circular(13)),
                      child: on ? bubbleText(x['text'], base, kana) : t('（空白）', style: base),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Pic(thumb(ch['id'], st), width: 130, height: 130),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Card2(margin: EdgeInsets.zero, [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 2, children: [
                _fmt(Text('B', style: body.copyWith(fontWeight: FontWeight.w700)), '粗體', off ? null : () => wrap('**')),
                _fmt(Text('I', style: body.copyWith(fontStyle: FontStyle.italic)), '斜體', off ? null : () => wrap('*')),
                _fmt(Text('S', style: body.copyWith(decoration: TextDecoration.lineThrough)), '刪除線', off ? null : () => wrap('~~')),
                _fmt(Text('</>', style: body.copyWith(fontFamily: 'Menlo', fontFamilyFallback: mono, fontSize: 12)), '行內程式碼', off ? null : () => wrap('`')),
                Container(width: 1, height: 17, color: p.edge, margin: const EdgeInsets.symmetric(horizontal: 5)),
                _fmt(t('標題'), '標題', off ? null : () => prefix('# ')),
                _fmt(t('清單'), '清單', off ? null : () => prefix('- ')),
                Container(width: 1, height: 17, color: p.edge, margin: const EdgeInsets.symmetric(horizontal: 5)),
                _fmt(t('假名'), kana ? '選一段漢字，加上假名' : '要先到設定的「一般」打開「漢字標示假名」', off || !kana ? null : () => wrap('{', '|かな}')),
              ]),
            ),
            Container(
              color: p.field,
              child: TextField(
                controller: md,
                focusNode: mdFocus,
                enabled: !off,
                minLines: 5,
                maxLines: 5,
                onChanged: changed,
                style: TextStyle(fontFamily: 'Menlo', fontFamilyFallback: mono, fontSize: 14, height: 1.6, color: p.ink),
                cursorColor: p.blue,
                decoration: const InputDecoration(border: InputBorder.none, contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: 10), isDense: true),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: t(err ?? note, style: dimS.copyWith(color: err != null ? p.bad : p.dim))),
                const SizedBox(width: 12),
                Text(tr('$n／$maxChars 字'), style: dimS.copyWith(color: n > maxChars ? p.bad : p.dim, fontWeight: n > maxChars ? FontWeight.w700 : null)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Opacity(
            opacity: off ? .45 : 1,
            child: IgnorePointer(
              ignoring: off,
              child: Card2(margin: EdgeInsets.zero, [
                R([
                  SizedBox(width: 76, child: t('字型', style: boldS)),
                  Expanded(
                    child: Pick<String>([for (final (k, n) in lineFonts) (k, tr(n), true)], x['font'], (v) {
                      cur!['font'] = v;
                      model.save();
                    }, expand: true),
                  ),
                ]),
                R([
                  SizedBox(width: 76, child: t('大小', style: boldS)),
                  Expanded(
                    child: Slide(
                      value: (x['size'] as num).toDouble(),
                      min: 10,
                      max: 28,
                      onChanged: (v) {
                        cur!['size'] = v.round();
                        model.later();
                      },
                    ),
                  ),
                  SizedBox(width: 34, child: Text('${x['size']}', textAlign: TextAlign.right, style: body)),
                ]),
                R([
                  gt('顏色'),
                  for (final c in colors)
                    Tap(
                      onTap: () {
                        cur!['color'] = c;
                        model.save();
                      },
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: hexColor(c),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0x33000000)),
                          boxShadow: c == x['color'] ? [BoxShadow(color: p.pane, spreadRadius: 2), BoxShadow(color: p.blue, spreadRadius: 4)] : null,
                        ),
                      ),
                    ),
                  ColorBox(x['color'], (v) {
                    cur!['color'] = v;
                    model.later();
                  }),
                ]),
                R([
                  Expanded(child: t('字型、大小、顏色只會改這一句。', style: dimS)),
                  Btn(applied.isEmpty ? '套用到這個狀態的每一句' : applied, () {
                    for (final l in lines) {
                      l['font'] = x['font'];
                      l['size'] = x['size'];
                      l['color'] = x['color'];
                    }
                    model.save();
                    setState(() => applied = '已套用');
                    Future.delayed(const Duration(milliseconds: 1500), () {
                      if (mounted) setState(() => applied = '');
                    });
                  }),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _tool(String icon, String tip, VoidCallback? f) => Tooltip(
        message: tr(tip),
        waitDuration: const Duration(milliseconds: 600),
        child: Opacity(
          opacity: f == null ? .35 : 1,
          child: HoverBox(onTap: f ?? () {}, pad: EdgeInsets.zero, child: SizedBox(width: 32, child: Center(child: ico(icon, 17, p.blue)))),
        ),
      );

  Widget _fmt(Widget label, String tip, VoidCallback? f) => Tooltip(
        message: tr(tip),
        waitDuration: const Duration(milliseconds: 600),
        child: Opacity(
          opacity: f == null ? .35 : 1,
          child: HoverBox(onTap: f ?? () {}, height: 27, pad: const EdgeInsets.symmetric(horizontal: 8), child: Center(widthFactor: 1, child: label)),
        ),
      );
}

/// 泡泡右邊指向人物的小尾巴
class _Tail extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final y = s.height / 2;
    canvas.drawPath(
      Path()
        ..moveTo(s.width - 1, y - 7)
        ..lineTo(s.width + 9, y)
        ..lineTo(s.width - 1, y + 7)
        ..close(),
      Paint()..color = const Color(0xfff28c1a),
    );
  }

  @override
  bool shouldRepaint(_Tail o) => false;
}

/// 自訂顏色：點開挑顏色或輸入色碼
class ColorBox extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const ColorBox(this.value, this.onChanged, {super.key});
  static const grid = [
    '#000000', '#434343', '#666666', '#999999', '#b7b7b7', '#ffffff', //
    '#980000', '#ff0000', '#ff9900', '#ffff00', '#00ff00', '#00ffff',
    '#4a86e8', '#0000ff', '#9900ff', '#ff00ff', '#e6b8af', '#f4cccc',
    '#85200c', '#990000', '#b45f06', '#bf9000', '#38761d', '#134f5c',
    '#1155cc', '#0b5394', '#351c75', '#741b47', '#cc4125', '#e06666',
  ];
  @override
  Widget build(BuildContext context) => Builder(
        builder: (ctx) => Tap(
          onTap: () async {
            final v = await showGlassMenu<String>(
              context: ctx,
              anchor: anchorOf(ctx),
              dark: p.dark,
              items: [GlassMenuItem<String>.custom((pick) => Padding(padding: const EdgeInsets.all(3), child: _ColorGrid(value, pick)))],
            );
            if (v != null) onChanged(v);
          },
          child: Container(
            width: 34,
            height: 26,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(border: Border.all(color: p.edge), borderRadius: BorderRadius.circular(7)),
            child: Container(decoration: BoxDecoration(color: hexColor(value), borderRadius: BorderRadius.circular(3))),
          ),
        ),
      );
}

class _ColorGrid extends StatelessWidget {
  final String value;
  final ValueChanged<String> pick;
  const _ColorGrid(this.value, this.pick);
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 186,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in ColorBox.grid)
              Tap(
                onTap: () => pick(c),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: hexColor(c), borderRadius: BorderRadius.circular(5), border: Border.all(color: c == value ? p.blue : const Color(0x33000000), width: c == value ? 2 : 1)),
                ),
              ),
          ]),
          const SizedBox(height: 8),
          Field(value, (v) {}, center: true, max: 7, onDone: (v) {
            final s = v.trim().startsWith('#') ? v.trim() : '#${v.trim()}';
            if (RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(s)) pick(s.toLowerCase());
          }),
        ]),
      );
}

// ───────────────────────── 匯入角色 ─────────────────────────

const prompts = [
  '可愛的小男孩角色，全身，站姿，雙腳分開，面向前方，手臂自然放下，\n乾淨的賽璐璐動畫風格，線條清楚，\n純綠色背景 (#00B140)，沒有影子，沒有地板，四周留白，正方形構圖',
  '同一個角色坐在桌前打電腦，動作輕柔，\n鏡頭固定不動，背景維持純綠色，衣服和顏色不變，\n第一格和最後一格是同一個姿勢，可以無縫循環，\n長度 3 秒，每秒 16 格',
];

Future<void> saveAs(String name, String ext, String cmd, [Map<String, dynamic> extra = const {}]) async {
  final f = await getSaveLocation(suggestedName: '$name.$ext', acceptedTypeGroups: [XTypeGroup(label: ext, extensions: [ext])]);
  if (f != null) Bridge.send({'cmd': cmd, 'path': f.path, ...extra});
}

/// 拖放區
Widget dropZone(List<Widget> children) => CustomPaint(
      painter: Dashed(shell.hover ? p.blue : p.dropEdge, 10, width: 1.5),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: shell.hover ? Color.alphaBlend(p.blue.withValues(alpha: .08), p.card) : p.card,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(children: children),
      ),
    );

class ImportWin extends StatefulWidget {
  const ImportWin({super.key});
  @override
  State<ImportWin> createState() => _ImportWinState();
}

class _ImportWinState extends State<ImportWin> {
  int step = 0;
  bool copied = false;
  final sc = ScrollController();

  @override
  Widget build(BuildContext context) {
    final pack = shell.arg == 'pack';
    final res = shell.result;
    final spec = [
      ('檔案格式', '動態 WebP、APNG、GIF、靜態 PNG', '動態 WebP'),
      ('背景', '必須透明（MP4 沒有透明，不能用）', '透明'),
      ('尺寸', '正方形，256～1024', '800×800'),
      ('長度', '1～8 秒，最多 120 格', '3～4 秒'),
      ('速度', '每秒 8～30 格', '12～16 格'),
      ('循環', '頭尾同一個姿勢，才不會跳一下', '完全相同'),
      ('檔案大小', '30 MB 以內', '約 10 MB'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      topBar(pack ? t('匯入整套角色') : Text('${tr('匯入動畫：')}${model.nm(shell.arg)}')),
      Expanded(
        child: Scroll(
          controller: sc,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            dropZone([
              t(pack ? '一次匯入所有狀態，存成新的設定檔。' : '只會換掉這一個狀態的動畫，其他狀態不變。', style: dimS, align: TextAlign.center),
              const SizedBox(height: 12),
              t(pack ? '把資料夾或 ZIP 拖到這裡，或' : '把動畫拖到這裡，或', align: TextAlign.center),
              const SizedBox(height: 9),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Btn(pack ? '選擇 ZIP…' : '選擇檔案…', shell.busy
                    ? null
                    : () async {
                        final f = await openFile(acceptedTypeGroups: [
                          pack ? const XTypeGroup(label: 'ZIP', extensions: ['zip']) : const XTypeGroup(label: 'WebP, APNG, GIF, PNG', extensions: ['webp', 'png', 'apng', 'gif']),
                        ]);
                        if (f != null) Bridge.send({'cmd': 'import', 'path': f.path});
                      }, kind: BtnKind.main),
                if (pack) ...[
                  const SizedBox(width: 6),
                  Btn('選擇資料夾…', shell.busy
                      ? null
                      : () async {
                          final d = await getDirectoryPath();
                          if (d != null) Bridge.send({'cmd': 'import', 'path': d});
                        }),
                ],
              ]),
              if (res != null) res['checking'] == true ? Padding(padding: const EdgeInsets.only(top: 10), child: t('正在檢查…')) : results(res['lines']),
            ]),
            if (pack) ...[
              h2('整套要怎麼放', first: true),
              Card2([
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    t('把各狀態的動畫放進同一個資料夾，或壓成一個 ZIP，檔名照這樣取就會自動對好：'),
                    pre(
                        '${tr('我的角色')}/\n  working.webp    ${tr('工作中')}\n  happy.webp      ${tr('開心')}\n  sleeping.webp   ${tr('睡著')}\n  waiting.webp    ${tr('等待')}\n  idle.webp       ${tr('閒置（必要，其他沒給的狀態都用它代替）')}\n  pet.json        ${tr('名稱、台詞、自訂狀態、顯示時機（可以不放）')}'),
                  ]),
                ),
                R(main: MainAxisAlignment.end, [Btn('另存範例套件…', () => saveAs('sample', 'zip', 'sample_pack'))]),
              ]),
            ],
            h2('每個動畫的規格', first: !pack),
            Card2([
              Table(
                columnWidths: const {0: FixedColumnWidth(132), 1: FlexColumnWidth(), 2: IntrinsicColumnWidth()},
                border: TableBorder(horizontalInside: BorderSide(color: p.edge)),
                children: [
                  TableRow(children: [for (final h in ['項目', '可以接受', '建議']) _cell(t(h, style: dimS))]),
                  for (final (a, b, c) in spec) TableRow(children: [_cell(t(a, style: boldS)), _cell(t(b)), _cell(t(c))]),
                ],
              ),
            ]),
            h2('用 AI 產生'),
            Card2([
              R([
                Expanded(child: t('先畫一張全身圖，再讓它動起來，最後去掉綠色背景。')),
                Seg(const ['1 畫圖', '2 變成動畫'], step, (i) => setState(() => step = i)),
              ]),
              Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), child: pre(tr(prompts[step]))),
              R(main: MainAxisAlignment.end, [
                Btn('另存範例檔…', () => saveAs('sample', 'webp', 'sample_clip')),
                Btn(copied ? '已複製' : '複製提示詞', () {
                  Clipboard.setData(ClipboardData(text: tr(prompts[step])));
                  setState(() => copied = true);
                  Future.delayed(const Duration(milliseconds: 1500), () {
                    if (mounted) setState(() => copied = false);
                  });
                }),
              ]),
            ]),
          ]),
        ),
      ),
    ]);
  }

  Widget _cell(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), child: w);
}

// ───────────────────────── 匯出與匯入全部設定 ─────────────────────────

/// 代號、名稱、內容、換到別台電腦時要注意的事
const parts = [
  ('who', '人物與狀態', '匯入的動畫、設定檔、顯示時機', '「開啟某個程式」的時機，這台沒有那個程式就不會觸發'),
  ('say', '台詞', '每一句的內容、字型、大小、顏色', '這台沒有的字型會改用系統預設'),
  ('look', '外觀與位置', '大小、透明度、層級', '人物會留在這台電腦目前的位置'),
  ('ai', 'AI 連動', '自訂連動的名稱和網址', '為了安全，匯入後都是關閉的，要你自己打開'),
  ('misc', '一般與語言', '介面語言、介面大小、假名、點一下會說話', '開機自動啟動不會跟著帶過去'),
];

class TransferWin extends StatefulWidget {
  const TransferWin({super.key});
  @override
  State<TransferWin> createState() => _TransferWinState();
}

class _TransferWinState extends State<TransferWin> {
  late final ex = shell.arg != 'import';
  final on = {for (final p in parts) p.$1};
  final sc = ScrollController();
  List? kept; // 備份檔裡有的部分

  @override
  Widget build(BuildContext context) {
    final res = shell.result;
    // 匯入：先打開備份檔，才知道裡面有哪些部分
    if (res != null && res['checking'] == true) kept = null;
    if (res != null && res['parts'] != null) kept = res['ok'] == true ? List.from(res['parts']) : null;
    final List avail = ex ? parts.map((x) => x.$1).toList() : (kept ?? []);
    final opened = ex || kept != null;
    final pick = parts.where((x) => avail.contains(x.$1) && on.contains(x.$1)).map((x) => x.$1).toList();
    final finished = res != null && res['parts'] == null && res['checking'] != true;
    final done = finished && res['ok'] == true && !ex;
    final sum = finished ? (res['lines'] as List).map((l) => tr(l[1])).join(' ') : !opened ? '' : pick.isEmpty ? tr('至少要選一項') : '';
    final sumColor = finished ? (res['ok'] == true ? p.ok : p.bad) : p.dim;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      topBar(t(ex ? '匯出全部設定' : '匯入全部設定')),
      Expanded(
        child: Scroll(
          controller: sc,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!ex)
              dropZone([
                t('把備份檔拖到這裡，或'),
                const SizedBox(height: 9),
                Btn('選擇備份檔…', shell.busy
                    ? null
                    : () async {
                        final f = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'petbackup', extensions: ['petbackup'])]);
                        if (f != null) Bridge.send({'cmd': 'import', 'path': f.path});
                      }, kind: BtnKind.main),
                if (res != null && (res['parts'] != null || res['checking'] == true))
                  res['checking'] == true ? Padding(padding: const EdgeInsets.only(top: 10), child: t('正在檢查…')) : results(res['lines']),
              ]),
            if (opened) ...[
              h2(ex ? '要包含哪些' : '要恢復哪些', first: ex),
              Card2([
                for (final (k, n, d, w) in parts.where((x) => avail.contains(x.$1)))
                  R([
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        t(n, style: boldS),
                        t(d, style: dimS),
                        if (!ex) t(w, style: dimS),
                      ]),
                    ),
                    Sw(on.contains(k), (v) => setState(() => v ? on.add(k) : on.remove(k))),
                  ]),
              ]),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: t(ex ? 'API 金鑰：目前沒有儲存任何金鑰，加入聊天功能之後才會用到。' : '匯入前會自動備份目前的設定，可以到「一般」復原。同名的人物會兩個都留著，不會覆蓋。', style: dimS),
              ),
            ],
          ]),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        decoration: BoxDecoration(color: p.card, border: Border(top: BorderSide(color: p.edge))),
        child: Row(children: [
          Expanded(child: Text(sum, style: dimS.copyWith(color: sumColor))),
          const SizedBox(width: 8),
          Btn(done ? '關閉' : '取消', shell.close),
          const SizedBox(width: 8),
          Btn(ex ? '匯出…' : '匯入', !opened || pick.isEmpty || done
              ? null
              : () {
                  if (ex) {
                    final d = DateTime.now();
                    final name = 'Kintoun-${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                    saveAs(name, 'petbackup', 'export_all', {'parts': pick});
                  } else {
                    Bridge.send({'cmd': 'import_all', 'parts': pick});
                  }
                }, kind: BtnKind.main),
        ]),
      ),
    ]);
  }
}
