// 設定視窗的五個分頁：一般、AI 連動、人物與狀態、外觀與位置、關於。
import 'dart:io';
import 'dart:math' as math;
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'bridge.dart';
import 'glass_menu.dart';
import 'i18n.dart';
import 'model.dart';
import 'shell.dart';
import 'settings_chat.dart';
import 'ui.dart';
import 'win.dart';

Widget page() {
  // 沒裝的那一區：只顯示要安裝的提示（聊天寵物、快速提問的頁面自己會說明）
  final miss = Side.missingFor(shell.tab);
  // 沒裝桌面寵物時它的頁面都不在側欄裡；萬一跳到了（例如記得的上一頁），改顯示「安裝桌面寵物」
  if (miss == '桌面寵物' || shell.tab == 'p_get') return const PetGetPage();
  if (miss != null) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [needInstall(miss)]);
  }
  return _page();
}

Widget _page() => switch (shell.tab) {
      'c_general' => ChatGeneralPage(), // 不要 const：設定改了要重畫
      'c_sources' => ChatSourcesPage(), // 不要 const：設定改了要重畫
      'c_model' => ChatModelPage(), // 不要 const：設定改了要重畫
      'c_look' => ChatLookPage(), // 不要 const：設定改了要重畫
      'c_keys' => ChatKeysPage(), // 不要 const：設定改了要重畫
      'c_pet' => ChatPetPage(), // 不要 const：設定改了要重畫
      'c_quick' => ChatQuickPage(), // 不要 const：設定改了要重畫
      'ai' => AiPage(),
      'who' => WhoPage(),
      'look' => LookPage(),
      'about' => AboutPage(),
      _ => MiscPage(),
    };

// ignore_for_file: non_constant_identifier_names
Map<String, dynamic> get C => model.c;
Map<String, dynamic> get ST => model.st;

/// 「確定嗎？」那一列
List<Widget> confirm(String id, String warn, String yes, VoidCallback ok, {String ask = '…'}) => shell.sure == id
    ? [
        Expanded(child: t(warn, style: body.copyWith(color: p.bad))),
        Btn('取消', () {
          shell.sure = '';
          model.changed();
        }),
        Btn(yes, ok, kind: BtnKind.bad),
      ]
    : [
        Btn(ask, () {
          shell.sure = id;
          model.changed();
        }),
      ];

// ───────────────────────── 一般 ─────────────────────────

double? _scaleLive;

class MiscPage extends StatelessWidget {
  const MiscPage({super.key});
  @override
  Widget build(BuildContext context) {
    final scale = _scaleLive ?? (C['scale'] as num).toDouble();
    final sure = shell.sure == 'reset';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card2([
        R([gt('開機自動啟動'), Sw(ST['autostart'] == true, (v) => Bridge.send({'cmd': 'autostart', 'on': v}))]),
        if (hasChat)
          R([
            gt('開機時打開聊天視窗', '關掉時開機只在背景待命，要用時按快捷鍵或點選單列圖示。自己點開程式時一定會打開。'),
            Sw(C['chat_at_login'] == true, (v) => _set('chat_at_login', v)),
          ]),
        if (hasPet) R([gt('顯示桌面寵物', '關掉時人物會藏起來、不跑動畫，只留聊天視窗。'), Sw(C['pet'] != false, (v) => _set('pet', v))]),
        if (hasPet && !hasChat) R([gt('點一下會說話'), Sw(C['talk'] == true, (v) => _set('talk', v))]),
      ]),
      h2('介面大小'),
      Card2([
        R([
          SizedBox(width: 90, child: t('縮放', style: boldS)),
          Expanded(
            child: Slide(
              value: scale,
              min: 75,
              max: 200,
              step: 5,
              onChanged: (v) {
                _scaleLive = v;
                model.changed();
              },
              onEnd: (v) {
                _scaleLive = null;
                C['scale'] = v.round();
                model.save();
                Win.fit(); // 視窗也跟著變大變小
              },
            ),
          ),
          SizedBox(width: 44, child: Text('${scale.round()}%', textAlign: TextAlign.right, style: body)),
          Btn('還原', C['scale'] == 100 ? null : () {
            _set('scale', 100);
            Win.fit();
          }),
        ]),
        dimRow(hasPet ? '只會改變設定視窗的文字和按鈕大小。人物的大小在「外觀與位置」調整。' : '只會改變設定視窗的文字和按鈕大小。'),
      ]),
      Card2([
        R([
          gt('玻璃效果', C['glass'] == 'lite'
              ? '霧面玻璃：不折射，比較省記憶體（聊天視窗約少 60 MB）。'
              : '完整 Liquid Glass：玻璃會折射後面的畫面，比較吃記憶體。'),
          Seg(const ['完整 Liquid Glass', '霧面玻璃'], C['glass'] == 'lite' ? 1 : 0, (i) => _changeGlass(context, i == 0 ? 'full' : 'lite')),
        ]),
        dimRow(Platform.isMacOS
            ? '換玻璃效果要重開聊天視窗和設定視窗。macOS 的霧面玻璃用系統原生的按鈕樣式，不透明。'
            : '換玻璃效果要重開聊天視窗和設定視窗。'),
      ]),
      Card2([
        R([
          gt('介面語言'),
          Pick<String>([for (final (k, n) in [('sys', '跟隨系統'), ...langNames]) (k, k == 'sys' ? tr(n) : n, true)], '${C['lang']}', (k) => _set('lang', k)),
        ]),
        if (hasPet) R([gt('漢字標示假名', '打開後，編輯台詞時才能加假名；關掉時只顯示漢字。'), Sw(C['kana'] == true, (v) => _set('kana', v))]),
      ]),
      h2('全部設定'),
      Card2([
        R([gt('匯出全部設定', hasPet ? '把設定、人物和台詞存成一個檔案，換電腦或備份時用。' : '把設定存成一個檔案，換電腦或備份時用。'), Btn('匯出…', () => shell.open('transfer', 'export'))]),
        R([gt('匯入全部設定', '從備份檔恢復，可以只挑需要的部分。'), Btn('匯入…', () => shell.open('transfer', 'import'))]),
        if (model.canUndo) R([gt('復原上一次匯入', '回到匯入之前的設定。'), Btn('復原', () => Bridge.send({'cmd': 'undo'}))]),
      ]),
      h2('重設'),
      Card2([
        R([
          gt('全部恢復預設', sure ? '確定嗎？台詞、顯示時機和 AI 連動都會清掉。' : '匯入的角色會保留。'),
          if (sure) ...[
            Btn('取消', () {
              shell.sure = '';
              model.changed();
            }),
            Btn('確定恢復', () {
              shell.sure = '';
              Bridge.send({'cmd': 'reset'});
            }, kind: BtnKind.bad),
          ] else
            Btn('恢復預設…', () {
              shell.sure = 'reset';
              model.changed();
            }),
        ]),
      ]),
    ]);
  }
}

/// 換玻璃效果：要重開視窗才會套用，先問（AI 正在回答會被打斷）
Future<void> _changeGlass(BuildContext context, String v) async {
  if (C['glass'] == v) return;
  final r = await askChoice(
    context,
    dark: p.dark,
    title: tr('要重開聊天視窗和設定視窗嗎？'),
    info: tr('換玻璃效果要重開視窗才會套用。聊天視窗裡正在回答的 AI 會被中斷，對話紀錄不會不見。'),
    buttons: [tr('現在重開'), tr('下次打開時再套用'), tr('取消')],
  );
  if (r == 2) return;
  _set('glass', v);
  if (r == 0) Bridge.send({'cmd': 'relaunch'});
}

void _set(String k, dynamic v) {
  C[k] = v;
  model.save();
}

// ───────────────────────── AI 連動 ─────────────────────────

const tools = [('claude', 'Claude Code'), ('copilot', 'GitHub Copilot'), ('antigravity', 'Google Antigravity')];

/// 關掉 AI 後還剩下的反應
List<(String, List)> remain() => [
      for (final s in model.states)
        if ((s['when'] as List).where((g) => !trig(g).$4).isNotEmpty) (model.nm(s['key']), (s['when'] as List).where((g) => !trig(g).$4).toList()),
    ];

final _expanded = <String>{};

class AiPage extends StatelessWidget {
  const AiPage({super.key});
  @override
  Widget build(BuildContext context) {
    final on = C['ai_on'] == true;
    final busy = List.from(ST['busy'] ?? []);
    final rest = remain();
    final restList = bullets(
      [
        for (final (n, l) in rest)
          Text.rich(TextSpan(children: [TextSpan(text: n, style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: colon + names(l))]), style: body),
      ],
      pad: const EdgeInsets.fromLTRB(0, 3, 0, 0),
    );
    final anyOn = (C['tools'] as Map).values.any((v) => v == true) || (C['custom'] as List).any((c) => c['on'] == true);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card2([
        R([
          icBox('b', ico('ai', 16, Colors.white)),
          gt('使用 AI 連動', '讓人物知道 AI 正在做什麼，跟著換動作。'),
          Sw(on, (v) => _set('ai_on', v)),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: on
              ? [
                  t('開啟時', style: body.copyWith(fontWeight: FontWeight.w700)),
                  bullets([t('AI 思考、用工具、等你回覆、做完時，人物會換動作'), t('會在你勾選的 AI 工具裡加上通知，不會讀取對話內容')], pad: const EdgeInsets.fromLTRB(0, 3, 0, 0)),
                  const SizedBox(height: 9),
                  t('如果關掉，只剩這些反應', style: body.copyWith(fontWeight: FontWeight.w700)),
                  restList,
                ]
              : [
                  t('目前關閉，人物只剩這些反應', style: body.copyWith(fontWeight: FontWeight.w700)),
                  restList,
                  const SizedBox(height: 9),
                  t('已經加到 AI 工具裡的通知都移除了。勾選紀錄還在，重新打開就恢復。', style: dimS),
                ]),
        ),
      ]),
      if (on) ...[
        h2('AI 工具'),
        Card2([
          for (final (k, n) in tools) _toolRow(k, n, busy),
          ListenableBuilder(
            listenable: chatPrefs, // 聊天來源晚一點才讀到
            builder: (context, _) => dimRow(anyOn || (hasChat && chatPrefs.sources.any((s) => s['removable'] == true && !(C['chat_sources_off'] as List? ?? const []).contains(s['id'])))
                ? '其中一個在工作，人物就會跟著工作；全部做完才會慶祝。'
                : '一個都沒開：人物只會單純顯示，不會跟著任何 AI 切換。'),
          ),
        ]),
        Details(
          id: 'what',
          summary: '連動會改動什麼…',
          lines: const [
            'Claude Code：在 ~/.claude/settings.json 加上通知，原本的設定都保留，修改前先備份。',
            'GitHub Copilot：在 ~/.copilot/hooks 放一個獨立檔案。目前支援 Copilot CLI。',
            'Google Antigravity：在 ~/.gemini/config/hooks.json 加上通知，App、IDE 和指令版共用。',
          ],
        ),
        if (hasChat) ...[h2('聊天的 AI 來源'), _ChatSources(busy)],
        h2('自訂連動'),
        for (var i = 0; i < (C['custom'] as List).length; i++) CustomCard(i, busy),
        if ((C['custom'] as List).isEmpty) Card2([dimRow('還沒有自訂連動。其他 AI 軟體也能用這個方式通知人物。')]),
        Align(
          alignment: Alignment.centerRight,
          child: Btn('新增自訂連動…', () {
            (C['custom'] as List).add({
              'id': C['next_id'],
              'name': tr('新的連動'),
              'on': true,
              'relay': true,
              'url': '',
            });
            C['next_id'] = (C['next_id'] as int) + 1;
            model.save();
          }),
        ),
      ],
    ]);
  }

  Widget _toolRow(String k, String n, List busy) {
    final on = C['tools'][k] == true, found = ST['found']?[k] == true, err = ST['errors']?[k], b = busy.contains(k);
    final Widget status = err != null
        ? Text.rich(TextSpan(children: [
            TextSpan(text: tr('設定檔改不動，所以還沒連動。原本的內容沒有被改。'), style: TextStyle(color: p.bad)),
            TextSpan(text: ' $err'),
          ]), style: dimS)
        : on
            ? b
                ? t('正在工作', style: dimS.copyWith(color: p.link))
                : found
                    ? t('已連動', style: dimS.copyWith(color: p.ok))
                    : t('已勾選，安裝後就會生效', style: dimS)
            : t(found ? '沒有連動' : '這台電腦沒有找到', style: dimS);
    return R([
      Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.dark ? Colors.white : const Color(0xffe3e3e6))),
        child: SvgPicture.asset('assets/logo/$k.svg', width: 21, height: 21),
      ),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n, style: boldS),
          status,
          if (on && k == 'claude') t('已經開著的 Claude Code 要重新打開才會生效。', style: dimS),
        ]),
      ),
      Sw(on, (v) {
        C['tools'][k] = v;
        model.save();
      }),
    ]);
  }
}

/// 在「聊天 > AI 來源」自己加的來源：用 Kumohane AI 跟它聊天時，人物要不要跟著動（關掉的記在 chat_sources_off）
class _ChatSources extends StatelessWidget {
  final List busy;
  const _ChatSources(this.busy);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: chatPrefs,
        builder: (context, _) {
          if (!chatPrefs.loaded) Bridge.send({'cmd': 'chat_get'});
          final list = chatPrefs.sources.where((s) => s['removable'] == true).toList();
          final off = List<String>.from(C['chat_sources_off'] as List? ?? const []);
          return Card2([
            for (final s in list)
              R([
                ChatSourcesPage.logo(s),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${s['name']}', style: boldS),
                    off.contains(s['id'])
                        ? t('沒有連動', style: dimS)
                        : busy.contains('chat-${s['id']}')
                            ? t('正在工作', style: dimS.copyWith(color: p.link))
                            : t('已連動', style: dimS.copyWith(color: p.ok)),
                  ]),
                ),
                Sw(!off.contains(s['id']), (v) => _set('chat_sources_off', [for (final x in off) if (x != s['id']) x, if (!v) '${s['id']}'])),
              ]),
            dimRow(list.isEmpty ? '還沒有新增來源。在「聊天」的「AI 來源」新增後，這裡就能選。' : '用 Kumohane AI 跟這些 AI 聊天時，人物會跟著動。在別的地方使用時不會知道。'),
          ]);
        },
      );
}

/// 可以展開的說明（像網頁的 details）
class Details extends StatelessWidget {
  final String id, summary;
  final List<String> lines;
  const Details({super.key, required this.id, required this.summary, required this.lines});
  @override
  Widget build(BuildContext context) {
    final open = _expanded.contains(id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 0, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Tap(
          onTap: () {
            open ? _expanded.remove(id) : _expanded.add(id);
            model.changed();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Transform.translate(
                offset: const Offset(-16, 0),
                child: Icon(open ? Icons.arrow_drop_down : Icons.arrow_right, size: 18, color: p.dim),
              ),
              Transform.translate(offset: const Offset(-14, 0), child: t(summary, style: dimS.copyWith(fontWeight: FontWeight.w600))),
            ]),
          ),
        ),
        if (open)
          for (final l in lines) Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 0), child: t(l, style: dimS)),
      ]),
    );
  }
}

class CustomCard extends StatelessWidget {
  final int i;
  final List busy;
  const CustomCard(this.i, this.busy, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = (C['custom'] as List)[i] as Map;
    final relay = c['relay'] == true;
    final url = c['url'] as String? ?? '';
    final bad = relay && url.isNotEmpty && !RegExp(r'^https?://[^\s/]+').hasMatch(url);
    final id = c['id'];
    final exe = model.init['exe'];
    return Card2([
      R([
        icBox('t', ico('ai', 16, Colors.white)),
        Expanded(
          child: Row(children: [
            Flexible(
              child: Field(c['name'], (v) {
                c['name'] = v;
                model.later();
              }, max: 40),
            ),
            if (c['on'] == true && busy.contains('custom-$id')) ...[const SizedBox(width: 6), t('正在工作', style: body.copyWith(color: p.link))],
          ]),
        ),
        Sw(c['on'] == true, (v) {
          c['on'] = v;
          model.save();
        }),
      ]),
      R([
        gt('連動方式'),
        Seg(const ['AI API 轉接', '執行指令'], relay ? 0 : 1, (n) {
          c['relay'] = n == 0;
          model.save();
        }),
      ]),
      if (relay) ...[
        R([
          SizedBox(width: 120, child: t('原本的 API 網址', style: boldS)),
          Expanded(
            child: Field(url, (v) {
              c['url'] = v.trim();
              model.later();
            }, hint: 'http://localhost:11434/v1', max: 300),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (bad)
              t('網址要以 http:// 或 https:// 開頭', style: body.copyWith(color: p.bad))
            else if (ST['relay_error'] != null && c['on'] == true)
              t('轉接打不開，可能有別的程式在用同一個連接埠。', style: body.copyWith(color: p.bad)),
            t('把你的聊天軟體改成連這個網址，人物就知道 AI 正在回覆。只在這台電腦裡轉送，不會記下內容或金鑰。', style: dimS),
            pre('http://127.0.0.1:${model.init['relayPort']}/$id/v1'),
          ]),
        ),
      ] else
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            t('任何程式在開始和結束時，各執行一行就行：', style: dimS),
            pre('"$exe" --state think --from custom-$id\n"$exe" --state done --from custom-$id'),
          ]),
        ),
      R(
        main: MainAxisAlignment.end,
        confirm('c$id', '刪掉後，原本連到這裡的軟體就不會再通知人物。', '確定刪除', () {
          (C['custom'] as List).removeWhere((x) => x['id'] == id);
          shell.sure = '';
          model.save();
        }, ask: '刪除…'),
      ),
    ]);
  }
}

// ───────────────────────── 人物與狀態 ─────────────────────────

class WhoPage extends StatelessWidget {
  const WhoPage({super.key});
  @override
  Widget build(BuildContext context) {
    if (shell.cur != 'all' && model.state(shell.cur) == null) shell.cur = 'all';
    return shell.cur == 'all' ? Overview() : OneState();
  }
}

String whenText(Map s) {
  final w = (s['when'] as List).where((g) => live(g)).toList();
  return w.isNotEmpty ? names(w) : (s['when'] as List).isNotEmpty ? tr('AI 連動已關閉，不會出現') : tr('只有手動指定時');
}

class Overview extends StatelessWidget {
  const Overview({super.key});
  @override
  Widget build(BuildContext context) {
    final pr = model.prof;
    final ask = shell.ask;
    final order = ['手動指定', if (C['ai_on'] == true) ...['等你回覆', 'AI 工作中', 'AI 剛做完'], '開啟某個程式', '排程', '電腦沒人用', if (C['ai_on'] == true) '太久沒用 AI', '平常'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card2([
        R([
          icBox('b', ico('save', 16, Colors.white)),
          gt('設定檔'),
          Pick<String>([
            for (final x in C['profiles'] as List) (x['name'] as String, x['name'] == '預設' ? tr('預設') : x['name'] as String, true),
          ], pr['name'], (v) {
            C['profile'] = v;
            shell.cur = 'all';
            model.save();
          }),
          Btn('另存新檔…', () => _ask('new')),
          Btn('改名…', () => _ask('ren')),
          Btn('刪除…', (C['profiles'] as List).length < 2 ? null : () => _ask('del')),
        ]),
        if (ask.isNotEmpty) R(main: MainAxisAlignment.end, _askRow(ask, pr)),
        R([
          gt('整套人物', '一次匯入或匯出所有狀態的動畫、台詞和顯示時機。'),
          Btn('匯出整套…', () async {
            final f = await getSaveLocation(suggestedName: '${_safe(pr['name'])}.zip', acceptedTypeGroups: const [XTypeGroup(label: 'ZIP', extensions: ['zip'])]);
            if (f != null) Bridge.send({'cmd': 'export_pack', 'path': f.path});
          }),
          Btn('匯入整套…', () => shell.open('import', 'pack'), kind: BtnKind.main),
        ]),
        if (shell.packRes.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 10), child: results(shell.packRes)),
      ]),
      h2('所有狀態'),
      LayoutBuilder(builder: (context, box) {
        final cols = math.max(1, ((box.maxWidth + 10) / (196 + 10)).floor());
        final w = (box.maxWidth - (cols - 1) * 10) / cols;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final s in model.states) SizedBox(width: w, child: _StateTile(s)),
          SizedBox(width: w, child: _AddTile()),
        ]);
      }),
      const SizedBox(height: 10),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2), child: t('點一下就能修改那個狀態。', style: dimS)),
      h2('同時符合好幾個時機時'),
      Card2([
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text('${tr('依這個順序決定：')}${spaced ? ' ' : ''}${order.map(tr).join(' → ')}', style: dimS.copyWith(height: 1.8)),
        ),
      ]),
    ]);
  }

  void _ask(String k) {
    shell.ask = k;
    model.changed();
  }

  List<Widget> _askRow(String ask, Map pr) {
    void ok(String name) {
      final profiles = C['profiles'] as List;
      if (ask == 'del') {
        profiles.remove(pr);
        C['profile'] = profiles.first['name'];
      } else {
        final n = name.trim();
        if (n.isEmpty || profiles.any((x) => !identical(x, ask == 'new' ? null : pr) && x['name'] == n)) return;
        if (ask == 'new') {
          profiles.add(_copy(pr)..['name'] = n);
        } else {
          pr['name'] = n;
        }
        C['profile'] = n;
      }
      shell.ask = '';
      model.save();
    }

    void no() {
      shell.ask = '';
      model.changed();
    }

    if (ask == 'del') {
      return [Expanded(child: t('要刪除這個設定檔嗎？人物的動畫會留著。', style: body.copyWith(color: p.bad))), Btn('取消', no), Btn('確定刪除', () => ok(''), kind: BtnKind.bad)];
    }
    var name = ask == 'new' ? '' : pr['name'] as String;
    return [
      Expanded(child: t(ask == 'new' ? '複製目前的設定檔，新的名稱：' : '新的名稱：')),
      Field(name, (v) => name = v, max: 30, width: 160, autofocus: true, selectAll: true, onDone: (v) {
        if (shell.ask.isNotEmpty) name = v;
      }),
      Btn('取消', no),
      _OkBtn(() => ok(name)),
    ];
  }
}

class _OkBtn extends StatelessWidget {
  final VoidCallback f;
  const _OkBtn(this.f);
  @override
  Widget build(BuildContext context) => Btn('確定', f, kind: BtnKind.main);
}

dynamic _copy(dynamic v) => v is Map ? {for (final e in v.entries) e.key: _copy(e.value)} : v is List ? [for (final x in v) _copy(x)] : v;
String _safe(String s) => s.replaceAll(RegExp(r'[\x00-\x1f/\\:*?"<>|]'), '_');

class _StateTile extends StatefulWidget {
  final Map s;
  const _StateTile(this.s);
  @override
  State<_StateTile> createState() => _StateTileState();
}

class _StateTileState extends State<_StateTile> {
  bool over = false;
  @override
  Widget build(BuildContext context) {
    final s = widget.s, k = s['key'] as String, ch = model.who(s['character']);
    return MouseRegion(
      onEnter: (_) => setState(() => over = true),
      onExit: (_) => setState(() => over = false),
      child: Tap(
        onTap: () => pickState(k),
        child: Container(
          constraints: const BoxConstraints(minHeight: 94),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(color: p.card, border: Border.all(color: over ? p.blue : p.edge), borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            Pic(thumb(ch['id'], k), width: 72, height: 72),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(model.nm(k), style: body.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
                Text(model.whoName(ch), style: dimS),
                Text(whenText(s), style: dimS),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Tap(
        onTap: addState,
        child: CustomPaint(
          painter: Dashed(p.edge, 10),
          child: Container(
            height: 94,
            alignment: Alignment.center,
            child: Text('＋  ${tr('新增自訂狀態')}', style: body.copyWith(color: p.link, fontWeight: FontWeight.w600)),
          ),
        ),
      );
}

/// 虛線框
class Dashed extends CustomPainter {
  final Color c;
  final double r;
  final double width;
  Dashed(this.c, this.r, {this.width = 1});
  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(r)));
    final paint = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, d + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(Dashed o) => o.c != c;
}

class OneState extends StatelessWidget {
  const OneState({super.key});
  @override
  Widget build(BuildContext context) {
    final k = shell.cur, s = model.state(k)!, ch = model.who(s['character']);
    final act = (s['when'] as List).where((g) => live(g)).toList(), dead = (s['when'] as List).where((g) => !live(g)).toList();
    final builtin = builtinNames.containsKey(k);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 212,
          child: Card2([
            Container(
              height: 212,
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.stageA, p.stageB])),
              alignment: Alignment.bottomCenter,
              child: Pic(clip(ch['id'], k), width: 206, height: 206, align: Alignment.bottomCenter),
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), child: Text(model.whoName(ch), style: dimS)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Card2([
            R([gt('使用的角色')]),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
              child: LayoutBuilder(builder: (context, box) {
                final cols = math.max(1, ((box.maxWidth + 8) / (92 + 8)).floor());
                final w = (box.maxWidth - (cols - 1) * 8) / cols;
                return Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final x in model.chars) SizedBox(width: w, child: _CharBtn(x, k, x['id'] == ch['id'])),
                  SizedBox(
                    width: w,
                    child: Tap(
                      onTap: () => shell.open('import', k),
                      child: Container(
                        height: 104,
                        decoration: BoxDecoration(color: p.field, border: Border.all(color: p.edge), borderRadius: BorderRadius.circular(9)),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          SizedBox(height: 70, child: Center(child: ico('add', 26, p.link))),
                          t('匯入…', style: dimS.copyWith(color: p.link, fontSize: 12)),
                        ]),
                      ),
                    ),
                  ),
                ]);
              }),
            ),
            if (ch['builtin'] != true)
              R(
                main: MainAxisAlignment.end,
                confirm('ch', '刪掉後，用到它的狀態都會換回悟空。', '確定刪除', () {
                  shell.sure = '';
                  Bridge.send({'cmd': 'remove_character', 'id': s['character']});
                }, ask: '刪除這個角色…'),
              ),
          ]),
        ),
      ]),
      h2('什麼時候顯示'),
      Card2([
        if (act.isNotEmpty)
          bullets([for (final g in act) for (final x in trig(g).$3) t(x)])
        else
          dimRow(dead.isNotEmpty ? 'AI 連動已關閉，目前不會自動出現。' : '目前沒有設定，只有從選單手動指定時才會出現。'),
        R([
          gt(
            '顯示時機',
            null,
            Text.rich(
              TextSpan(children: [
                TextSpan(text: act.isNotEmpty ? names(act) : tr('沒有設定')),
                if (dead.isNotEmpty) TextSpan(text: '\n${tr('AI 連動已關閉，暫時沒有作用：')}${names(dead)}'),
              ]),
              style: dimS,
            ),
          ),
          Btn('調整…', () => shell.open('when', k)),
        ]),
      ]),
      h2('台詞'),
      Card2([
        R([gt('${(s['lines'] as List).length} 句台詞', '顯示時會隨機挑一句。內容、字型、大小、顏色都能改。'), Btn('編輯台詞…', () => shell.open('lines', k))]),
      ]),
      if (!builtin) ...[
        h2('自訂狀態'),
        Card2([
          R([
            gt('名稱'),
            SizedBox(
              width: 180,
              child: Field(s['name'], (v) {}, max: 20, onDone: (v) {
                final n = v.trim();
                if (n.isNotEmpty && n != s['name']) {
                  s['name'] = n;
                  model.save();
                }
              }),
            ),
          ]),
          R(
            main: MainAxisAlignment.end,
            confirm('st', '動畫會留著，台詞和顯示時機會刪掉。', '確定刪除', () {
              model.states.removeWhere((x) => x['key'] == k);
              shell.cur = 'all';
              shell.sure = '';
              model.save();
            }, ask: '刪除這個狀態…'),
          ),
        ]),
      ],
    ]);
  }
}

class _CharBtn extends StatelessWidget {
  final dynamic x;
  final String k;
  final bool on;
  const _CharBtn(this.x, this.k, this.on);
  @override
  Widget build(BuildContext context) => Tap(
        onTap: () {
          model.state(k)!['character'] = x['id'];
          shell.sure = '';
          model.save();
        },
        child: Container(
          height: 104,
          padding: const EdgeInsets.fromLTRB(4, 5, 4, 7),
          decoration: BoxDecoration(
            color: p.field,
            border: Border.all(color: on ? p.blue : p.edge, width: on ? 2 : 1),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Column(children: [
            Pic(thumb(x['id'], k), width: 70, height: 70),
            const Spacer(),
            Text(model.whoName(x), maxLines: 1, overflow: TextOverflow.ellipsis, style: body.copyWith(fontSize: 12, fontWeight: on ? FontWeight.w600 : FontWeight.w400)),
          ]),
        ),
      );
}

// ───────────────────────── 外觀與位置 ─────────────────────────

class LookPage extends StatelessWidget {
  const LookPage({super.key});
  @override
  Widget build(BuildContext context) {
    final lev = ['top', 'normal', 'bottom'].indexOf(C['level']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card2([
        Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Desk()),
        R([
          Expanded(child: t(C['locked'] == true ? '位置已鎖定，拖不動。要移動請先關掉下面的「鎖定位置」。' : '拖曳圖上的人物，桌面上的會同步移動', style: dimS)),
          Seg(const ['靠左', '置中', '靠右'], null, (i) {
            _free();
            _move(i / 2, 1);
            if (i == 2) {
              C['auto_right'] = true;
              model.save();
            }
          }),
        ]),
      ]),
      h2('外觀'),
      Card2([
        R([
          SizedBox(width: 90, child: t('大小', style: boldS)),
          Expanded(
            child: Slide(
              value: (C['height'] as num).toDouble(),
              min: 80,
              max: 600,
              step: 10,
              onChanged: (v) {
                C['height'] = v.round();
                model.later();
              },
            ),
          ),
          SizedBox(width: 44, child: Text('${C['height']}', textAlign: TextAlign.right, style: body)),
        ]),
        R([
          SizedBox(width: 90, child: t('透明度', style: boldS)),
          Expanded(
            child: Slide(
              value: (C['opacity'] as num).toDouble(),
              min: 20,
              max: 100,
              onChanged: (v) {
                C['opacity'] = v.round();
                model.later();
              },
            ),
          ),
          SizedBox(width: 44, child: Text('${C['opacity']}%', textAlign: TextAlign.right, style: body)),
        ]),
        R([gt('顯示層級'), Seg(const ['最上層', '一般視窗', '最底層'], lev, (i) => _set('level', ['top', 'normal', 'bottom'][i]))]),
      ]),
      h2('位置'),
      Card2([
        R([gt('自動置右', '不管換什麼動作，身體右邊都對齊同一條線。'), Sw(C['auto_right'] == true, (v) => _set('auto_right', v))]),
        R([gt('鎖定位置', '不會被不小心拖走，點一下仍然會說話。'), Sw(C['locked'] == true, (v) => _set('locked', v))]),
        R([gt('滑鼠完全穿過', '人物只負責顯示，點擊一律落到後面的視窗。'), Sw(C['click_through'] == true, (v) => _set('click_through', v))]),
      ]),
    ]);
  }
}

void _free() {
  if (C['auto_right'] == true) {
    C['auto_right'] = false;
    model.save();
  }
}

bool _queued = false;
void _move(double x, double y) {
  shell.px = x.clamp(0.0, 1.0);
  shell.py = y.clamp(0.0, 1.0);
  ST['screen'] = shell.mon;
  model.changed();
  if (_queued) return;
  _queued = true;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _queued = false;
    Bridge.send({'cmd': 'place', 'screen': shell.mon, 'x': shell.px, 'y': shell.py});
  });
}

/// 桌面縮圖：桌布加上人物，人物可以拖
class Desk extends StatelessWidget {
  const Desk({super.key});
  @override
  Widget build(BuildContext context) {
    final screens = model.init['screens'] as List;
    final sc = shell.mon < screens.length ? screens[shell.mon] : {'w': 16, 'h': 9};
    final ratio = (sc['w'] as num) / (sc['h'] as num);
    final top = isMac ? .022 : 0.0, low = isMac ? 0.0 : .034;
    return LayoutBuilder(builder: (context, box) {
      var w = math.min(box.maxWidth - 24, math.min(540.0, 300 * ratio));
      var h = w / ratio;
      if (h > 300) {
        h = 300;
        w = h * ratio;
      }
      // 邊框 6px 不算在裡面
      final iw = w - 12, ih = h - 12;
      final z = math.max(18.0, (C['height'] as num) * ((sc['ui'] as num?) ?? 1) / (sc['h'] as num) * ih);
      final useH = ih * (1 - top - low);
      final k = model.state(ST['state'] ?? '') != null ? ST['state'] as String : 'idle';
      final ch = model.who(model.state(k)!['character']);
      final onThis = shell.mon == ((ST['screen'] as num?) ?? 0);
      return Center(
        child: Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: p.dark ? const Color(0xff0b0b0d) : const Color(0xff3a3b40), width: 6),
            gradient: LinearGradient(
              begin: const Alignment(-.6, -1),
              end: const Alignment(.6, 1),
              colors: p.dark ? const [Color(0xff39475a), Color(0xff23282f)] : const [Color(0xffb9cbdc), Color(0xffe2e6ea)],
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: GestureDetector(
              // 在別的螢幕那一頁按一下桌面，就把人物搬過去
              onTapDown: onThis || C['locked'] == true
                  ? null
                  : (e) {
                      _free();
                      _move(e.localPosition.dx / iw, e.localPosition.dy / ih);
                    },
              child: Stack(children: [
                Positioned.fill(child: Pic('wallpaper/${shell.mon}', fit: BoxFit.cover)),
                if (onThis)
                  Positioned(
                    left: shell.px * (iw - z),
                    top: ih * top + shell.py * (useH - z),
                    width: z,
                    height: z,
                    child: GestureDetector(
                      onPanStart: C['locked'] == true
                          ? null
                          : (_) {
                              shell.hold = true;
                              _free();
                            },
                      onPanUpdate: C['locked'] == true
                          ? null
                          : (e) => _move(shell.px + e.delta.dx / (iw - z), shell.py + e.delta.dy / (useH - z)),
                      onPanEnd: (_) => shell.hold = false,
                      child: Opacity(
                        opacity: (C['opacity'] as num) / 100,
                        child: Pic(thumb(ch['id'], k), width: z, height: z),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
    });
  }
}

// ───────────────────────── 關於 ─────────────────────────

Future<void> _uninstall(BuildContext context) async {
  final r = await askChoice(
    context,
    dark: p.dark,
    title: tr('要解除安裝 Kumohane AI 嗎？'),
    info: tr('App 會移到垃圾桶。聊天和設定可以留著，之後重新安裝就能接著用。AI 工具自己的對話紀錄不會動。'),
    buttons: [tr('保留資料，解除安裝'), tr('資料也一起刪除'), tr('取消')],
  );
  if (r > 1) return;
  shell.uninstalling = true;
  shell.uninstallErr = '';
  model.changed();
  Bridge.send({'cmd': 'uninstall', 'wipe': r == 1, 'prompt': tr('輸入密碼就能移除 Kumohane AI。')});
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 18, 0, 22),
          child: Column(children: [
            Image.asset('assets/icon.png', width: 104),
            const SizedBox(height: 8),
            t('Kumohane AI', style: body.copyWith(fontSize: 21, fontWeight: FontWeight.w700)),
            t('版本 ${model.init['version']}', style: dimS),
          ]),
        ),
        Card2([
          R([gt('自動檢查更新', '每天到 GitHub 看一次有沒有新版，不會自動下載。'), Sw(C['check_updates'] == true, (v) => _set('check_updates', v))]),
          R([
            Expanded(child: t(shell.upd.isEmpty ? '按一下就能檢查有沒有新版本' : shell.upd, style: dimS)),
            Btn(shell.updGo ? '打開下載頁' : '立即檢查', shell.updBusy
                ? null
                : () {
                    if (shell.updGo) {
                      Bridge.send({'cmd': 'link', 'to': 'release'});
                    } else {
                      shell.updBusy = true;
                      shell.upd = '正在檢查…';
                      model.changed();
                      Bridge.send({'cmd': 'check_update'});
                    }
                  }),
          ]),
        ]),
        Card2([
          R([gt('原始碼'), Btn('打開 GitHub', () => Bridge.send({'cmd': 'link', 'to': 'repo'}))]),
          R([gt('回報問題'), Btn('打開 Issues', () => Bridge.send({'cmd': 'link', 'to': 'issues'}))]),
          R([gt('使用的開源軟體'), Btn('查看授權…', () => Bridge.send({'cmd': 'link', 'to': 'licenses'}))]),
        ]),
        // Windows 由系統的「應用程式」清單解除安裝
        if (model.mac)
          Card2([
            R([
              gt('解除安裝 Kumohane AI', shell.uninstallErr.isEmpty ? '會關掉 App、取消開機啟動，並拿掉加在 AI 工具裡的通知。' : shell.uninstallErr),
              Btn('解除安裝…', shell.uninstalling ? null : () => _uninstall(context)),
            ]),
          ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: t('非官方、非營利的粉絲作品，與《七龍珠》權利人及各 AI 公司無關。角色動畫由 AI 產生；各 AI 工具的名稱與標誌屬於各公司。', style: dimS),
        ),
      ]);
}
