// 設定視窗：首頁（選「聊天」或「桌面寵物」）和「聊天」那一區的各頁。
// 外觀、送出鍵、快捷鍵這些存在主設定檔（跟桌面寵物共用，存檔時由桌面寵物那隻檢查）；
// AI 來源和預設模型存在 chat.json，由設定視窗的管家直接讀寫，聊天視窗會自己發現並更新。
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'bridge.dart';
import 'chat.dart' show ChatBg, ChatPreview, syncChatLook;
import 'schemes.dart';
import 'glass.dart';
import 'i18n.dart';
import 'model.dart';
import 'shell.dart';
import 'ui.dart';
import 'win.dart';

// ignore_for_file: non_constant_identifier_names
Map<String, dynamic> get C => model.c;
Map<String, dynamic> get ST => model.st;

/// 有沒有裝聊天、桌面寵物（安裝時可以只選一個）
bool get hasChat => (model.init['comps'] as Map?)?['chat'] != false;
bool get hasPet => (model.init['comps'] as Map?)?['pet'] != false;

/// 聊天設定（chat.json）的內容，管家回覆時更新
class ChatPrefs extends ChangeNotifier {
  List<Map> sources = [];
  String? model, effort, mode, error, notice;
  bool loaded = false;
  /// 每收到一次回覆加一（新增來源時用來知道「這是剛剛那次的結果」）
  int seq = 0;

  void refresh() => notifyListeners();

  void take(dynamic a) {
    sources = List<Map>.from(a['sources'] as List? ?? []);
    model = a['model'] as String?;
    effort = a['effort'] as String?;
    mode = a['mode'] as String?;
    error = a['error'] as String?;
    notice = a['notice'] as String?;
    loaded = true;
    seq++;
    notifyListeners();
  }
}

final chatPrefs = ChatPrefs();

/// 快速提問設定要的清單：最近的對話、每個來源用過的資料夾（管家讀好送來）
final quickList = ValueNotifier<Map?>(null);

/// AI 工具的帳號狀態（`local:claude`、`<SSH 來源>:claude` → 狀態），管家查好就送來
class AuthState extends ChangeNotifier {
  final Map<String, Map> st = {};
  /// 正在等使用者在終端機裡完成的動作（key → login／install）
  final Map<String, String> waiting = {};
  final Map<String, Timer> _polls = {};
  bool asked = false;

  void take(dynamic a) {
    final key = '${a['key']}';
    final v = Map.from(a['status'] as Map? ?? {});
    if (v['pending'] == true) return; // 終端機打開了，等它
    if (v['failed'] != null) {
      _stop(key);
      st[key] = {...?st[key], 'failed': v['failed']};
      notifyListeners();
      return;
    }
    if (v['error'] != null && waiting.containsKey(key) && st[key]?['installed'] != null) {
      // 等待中查失敗（例如剛好在安裝）：先不蓋掉
    } else {
      st[key] = v;
    }
    final w = waiting[key];
    if ((w == 'login' && v['signedIn'] == true) ||
        (w == 'install' && v['installed'] == true && v['chat'] != false) ||
        (w == 'update' && v['installed'] == true && v['old'] != true)) {
      _stop(key);
    }
    notifyListeners();
  }

  void ask([List<String> keys = const []]) {
    asked = true;
    for (final k in keys) {
      st[k] = {'checking': true};
    }
    if (keys.isEmpty) {
      for (final k in st.keys) {
        st[k] = {'checking': true};
      }
    }
    Bridge.send({'cmd': 'auth_status', 'keys': keys});
    notifyListeners();
  }

  void act(String key, String action) {
    Bridge.send({'cmd': 'auth_action', 'key': key, 'action': action});
    if (action == 'logout') {
      st[key] = {'checking': true};
    } else {
      // 在終端機完成後自動更新：每 4 秒查一次，最多 5 分鐘
      _stop(key);
      waiting[key] = action;
      var left = 75;
      _polls[key] = Timer.periodic(const Duration(seconds: 4), (_) {
        if (--left <= 0) {
          _stop(key);
          notifyListeners();
          return;
        }
        Bridge.send({'cmd': 'auth_status', 'keys': [key]});
      });
    }
    notifyListeners();
  }

  void cancel(String key) {
    _stop(key);
    notifyListeners();
  }

  void _stop(String key) {
    _polls.remove(key)?.cancel();
    waiting.remove(key);
  }
}

final authState = AuthState();

const _toolNames = {'claude': 'Claude Code', 'agy': 'Antigravity', 'copilot': 'GitHub Copilot'};

class _Accounts extends StatelessWidget {
  const _Accounts();

  Widget _logo(String tool) {
    final asset = {'claude': 'claude', 'agy': 'antigravity', 'copilot': 'copilot'}[tool];
    if (asset == null) return Icon(Icons.memory, size: 26, color: p.dim);
    return Image.asset('assets/ai/$asset.png', width: 28, height: 28, color: tool == 'copilot' ? p.ink : null);
  }

  String _state(String tool, Map v) {
    if (v.isEmpty || v['checking'] == true) return tr('檢查中…');
    if (v['failed'] != null) return tr('${v['failed']}');
    if (v['error'] != null) return '${tr('查不到')}：${v['error']}';
    if (v['installed'] == false) return tr('沒有安裝');
    if (v['old'] == true) return '${tr('版本太舊，查不到登入狀態，請先更新')} · ${tr('版本')} ${v['version']}';
    final ver = v['version'] != null ? '${tr('版本')} ${v['version']}' : null;
    final parts = <String>[];
    if (v['signedIn'] == true) {
      parts.add(tr('已登入'));
      for (final k in ['account', 'how', 'plan']) {
        final x = v[k];
        if (x is String && x.isNotEmpty) parts.add(tr(x));
      }
    } else {
      parts.add(tr('還沒登入'));
    }
    if (ver != null) parts.add(ver);
    return parts.join(' · ');
  }

  Widget _row(String key, String tool, String title) {
    final v = authState.st[key] ?? {};
    final w = authState.waiting[key];
    final busy = v.isEmpty || v['checking'] == true;
    final installed = v['installed'] == true;
    final signed = v['signedIn'] == true;
    final remote = !key.startsWith('local:');
    final ok = installed && signed;
    return R([
      _logo(tool),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: boldS),
          Text(
            w != null ? tr(w == 'login' ? '請在打開的終端機視窗裡完成登入，好了會自動更新' : w == 'update' ? '請在打開的終端機視窗裡看更新進度，好了會自動更新' : '請在打開的終端機視窗裡看安裝進度，好了會自動更新') : _state(tool, v),
            style: dimS.copyWith(color: w == null && v['failed'] != null ? p.bad : (w == null && ok ? p.ok : null)),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ]),
      ),
      if (w != null)
        Btn('不等了', () => authState.cancel(key))
      else if (!busy) ...[
        if (v['installed'] == false && !(remote && tool == 'agy')) Btn(tool == 'agy' ? '下載…' : '安裝…', () => authState.act(key, 'install')),
        if (installed && v['old'] == true) Btn('更新…', () => authState.act(key, 'update'), kind: BtnKind.main),
        if (installed && !signed && v['old'] != true) Btn('登入…', () => authState.act(key, 'login'), kind: BtnKind.main),
        if (installed && signed) Btn('重新登入…', () => authState.act(key, 'login')),
        if (installed && signed && tool != 'copilot') Btn('登出', () => authState.act(key, 'logout'), kind: BtnKind.bad),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: authState,
        builder: (context, _) {
          if (!authState.asked) {
            WidgetsBinding.instance.addPostFrameCallback((_) => authState.ask());
          }
          final ssh = chatPrefs.sources.where((s) => s['kind'] == 'ssh').toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Card2([
              dimRow('登入要在終端機視窗裡完成：按「登入…」會打開終端機跑那個工具自己的登入指令（多半會開瀏覽器）。Kumohane AI 不會看到你的密碼。'),
              for (final tool in _toolNames.keys) _row('local:$tool', tool, '${tr('這台電腦')} · ${_toolNames[tool]}'),
              for (final s in ssh) _row('${s['id']}:claude', 'claude', '${s['name']}'),
              R(main: MainAxisAlignment.end, [Btn('重新檢查', () => authState.ask())]),
            ]),
          ]);
        },
      );
}

void _set(String k, dynamic v) {
  C[k] = v;
  model.save();
}

// ───────────────────────── 首頁 ─────────────────────────

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Widget _card(String icon, String title, String desc, String area, bool installed) => Expanded(
        child: Opacity(
          // 沒裝的反白，點了顯示要安裝
          opacity: installed ? 1 : .45,
          child: GlassTap(
            dark: p.dark,
            radius: 22,
            height: 190,
            outline: p.edge,
            shadow: installed,
            lite: true,
            onTap: (_) => shell.goArea(area),
            padding: const EdgeInsets.all(22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ico(icon, 40, installed ? p.blue : p.dim, width: 1.5),
              const Spacer(),
              t(title, style: body.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              t(installed ? desc : '沒有安裝', style: dimS),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 18),
        Center(child: t('要設定哪一個？', style: body.copyWith(fontSize: 22, fontWeight: FontWeight.w700))),
        const SizedBox(height: 26),
        Row(children: [
          _card('chat', '聊天', 'AI 來源、預設模型與權限、外觀、快捷鍵與語音', 'chat', hasChat),
          const SizedBox(width: 16),
          _card('pet', '桌面寵物', '人物與狀態、外觀與位置、AI 連動、台詞', 'pet', hasPet),
        ]),
        if (shell.missing.isNotEmpty) ...[
          const SizedBox(height: 18),
          needInstall(shell.missing == 'pet' ? '桌面寵物' : '聊天'),
        ],
      ]);
}

/// 沒裝桌面寵物時，側欄「桌面寵物」底下唯一的一頁：說明＋到 GitHub 下載安裝檔
class PetGetPage extends StatelessWidget {
  const PetGetPage({super.key});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 30),
        Center(child: ico('pet', 56, p.blue, width: 1.5)),
        const SizedBox(height: 16),
        Center(child: t('沒有安裝桌面寵物', style: body.copyWith(fontSize: 20, fontWeight: FontWeight.w700))),
        const SizedBox(height: 10),
        Center(
          child: SizedBox(
            width: 420,
            child: t('桌面寵物會待在桌面上，跟著 AI 的狀態動：工作中、等你回答、做完了。也可以點它叫出快速提問。\n\n'
                '要用的話，從 GitHub 下載安裝檔，執行時勾選「桌面寵物」；聊天紀錄和設定都會留著。',
                style: dimS.copyWith(height: 1.5), align: TextAlign.center),
          ),
        ),
        const SizedBox(height: 22),
        Center(child: Btn('從 GitHub 下載安裝檔', () => Bridge.send({'cmd': 'link', 'to': 'release'}), kind: BtnKind.main)),
      ]);
}

/// 「要安裝○○才能用」的提示
Widget needInstall(String what) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: p.edge)),
      child: Row(children: [
        ico('about', 17, p.blue),
        const SizedBox(width: 10),
        Expanded(child: t(tr('沒有安裝「$what」。要用的話，重新執行安裝程式並勾選「$what」。'), style: body)),
      ]),
    );

/// 拉條一列：名稱、拉條、數值、還原
Widget slideRow(String name, String key, double min, double max, num def, {double step = 1, String unit = ''}) {
  final v = (C[key] as num? ?? def).toDouble();
  return R([
    SizedBox(width: 90, child: t(name, style: boldS)),
    Expanded(
      child: Slide(value: v, min: min, max: max, step: step, onChanged: (x) {
        C[key] = x.round();
        model.changed();
      }, onEnd: (x) => _set(key, x.round())),
    ),
    SizedBox(width: 54, child: Text('${v.round()}$unit', textAlign: TextAlign.right, style: body)),
    Btn('還原', v == def ? null : () => _set(key, def)),
  ]);
}

// ───────────────────────── 聊天：一般 ─────────────────────────

class ChatGeneralPage extends StatelessWidget {
  const ChatGeneralPage({super.key});
  @override
  // 開機、語言這些兩邊共用的設定在最上面的「一般」；這裡只放聊天自己的備份
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListenableBuilder(listenable: chatPrefs, builder: (context, _) => Card2([
              R([
                gt('匯出聊天設定', 'AI 來源、名字和圖示、釘選和改過的標題、預設模型、聊天的外觀和快捷鍵，還有 agy、Copilot、AI 網址的對話。Claude Code 的對話是它自己的檔案，不會放進去。'),
                Btn('匯出…', () async {
                  final f = await getSaveLocation(
                      suggestedName: 'kumohane-chat.chatbackup',
                      acceptedTypeGroups: const [XTypeGroup(label: 'chatbackup', extensions: ['chatbackup'])]);
                  if (f != null) Bridge.send({'cmd': 'chat_export', 'path': f.path, 'keys': _withKeys});
                }),
              ]),
              R([
                gt('連 API 金鑰一起匯出', '金鑰會用看得懂的文字存在檔案裡，檔案要收好，不要傳給別人。'),
                Sw(_withKeys, (v) {
                  _withKeys = v;
                  chatPrefs.refresh();
                }),
              ]),
              if (_importPath == null)
                R([
                  gt('匯入聊天設定', '會取代現在的聊天設定（舊的會留一份 chat.json.bak）。'),
                  Btn('匯入…', () async {
                    final f = await openFile(acceptedTypeGroups: const [XTypeGroup(label: 'chatbackup', extensions: ['chatbackup', 'zip'])]);
                    if (f == null) return;
                    _importPath = f.path;
                    chatPrefs.refresh();
                  }),
                ])
              else
                R([
                  Expanded(child: t('要用「${_importPath!.split(Platform.pathSeparator).last}」取代現在的聊天設定嗎？', style: body.copyWith(color: p.bad))),
                  Btn('取消', () {
                    _importPath = null;
                    chatPrefs.refresh();
                  }),
                  Btn('匯入', () {
                    Bridge.send({'cmd': 'chat_import', 'path': _importPath});
                    _importPath = null;
                    chatPrefs.refresh();
                  }, kind: BtnKind.bad),
                ]),
              if (chatPrefs.notice != null) dimRow(chatPrefs.notice!),
              if (chatPrefs.error != null)
                Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: t(chatPrefs.error!, style: body.copyWith(color: p.bad))),
            ])),
      ]);
}

bool _withKeys = true;
String? _importPath;

// ───────────────────────── 聊天：AI 來源 ─────────────────────────

/// 正在新增哪一種（ssh／api／acp），空的＝沒有在新增
String _adding = '';
final _form = <String, String>{};
int? _waitAdd;
String? _renaming;

class ChatSourcesPage extends StatelessWidget {
  const ChatSourcesPage({super.key});

  static Widget logo(Map s) {
    final img = s['image'];
    if (img is String && File(img).existsSync()) {
      return ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.file(File(img), width: 28, height: 28, fit: BoxFit.cover));
    }
    final sym = '${s['symbol']}';
    if (sym.startsWith('logo:')) {
      final n = sym.substring(5);
      return Image.asset('assets/ai/$n.png', width: 28, height: 28, color: n == 'copilot' ? p.ink : null);
    }
    return Icon(sym == 'globe' ? Icons.public : Icons.memory, size: 26, color: p.dim);
  }

  String _kind(Map s) => switch ('${s['kind']}') {
        'ssh' => 'SSH 遠端 · Claude Code',
        'api' => 'AI 網址',
        'acp' => 'ACP 指令',
        _ => '這台電腦找到的',
      };

  Widget _row(Map s) {
    final id = '${s['id']}';
    final renaming = _renaming == id;
    return R([
      logo(s),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (renaming)
            Field('${s['name']}', (_) {}, autofocus: true, selectAll: true, onDone: (v) {
              _renaming = null;
              Bridge.send({'cmd': 'chat_rename', 'id': id, 'name': v});
            })
          else
            Text(tr('${s['name']}'), style: boldS),
          Text([tr(_kind(s)), if ('${s['detail']}'.isNotEmpty) '${s['detail']}'].join(' · '), style: dimS, maxLines: 1, overflow: TextOverflow.ellipsis),
          // 從備份匯入的指令：看過、確認沒問題才啟用
          if (s['off'] == true) t('從備份匯入，還沒啟用。確認上面的指令或網址沒問題再啟用。', style: dimS),
        ]),
      ),
      if (s['off'] == true) Btn('啟用', () => Bridge.send({'cmd': 'chat_enable', 'id': id})),
      Btn('改名', () {
        _renaming = renaming ? null : id;
        chatPrefs.refresh();
      }),
      Btn('換圖示…', () async {
        final f = await openFile(acceptedTypeGroups: [const XTypeGroup(label: '圖片', extensions: ['png', 'jpg', 'jpeg', 'gif', 'webp'])]);
        if (f != null) Bridge.send({'cmd': 'chat_icon', 'id': id, 'path': f.path});
      }),
      if (s['image'] != null) Btn('預設圖示', () => Bridge.send({'cmd': 'chat_icon', 'id': id, 'path': null})),
      if (s['removable'] == true) Btn('移除', () => Bridge.send({'cmd': 'chat_remove', 'id': id}), kind: BtnKind.bad),
    ]);
  }

  Widget _field(String k, String label, String hint, {bool secret = false}) => R([
        SizedBox(width: 110, child: t(label, style: boldS)),
        Expanded(child: Field(_form[k] ?? '', (v) => _form[k] = v, hint: hint)),
        if (secret) t('存在系統鑰匙圈', style: dimS),
      ]);

  List<Widget> _addForm() => switch (_adding) {
        'ssh' => [
            dimRow('用 SSH 連到 VPS，直接用那台已經登入的 Claude Code。要先能用金鑰免密碼登入。'),
            _field('host', '主機', '例如 user@my-vps 或 ~/.ssh/config 裡的名字'),
            _field('jump', '跳板（可不填）', '要先經過哪一台才連得到'),
            _field('name', '顯示名稱（可不填）', '例如 家裡 VPS'),
          ],
        'api' => [
            dimRow('OpenAI 相容的網址（例如自己架的服務）。金鑰只存在這台電腦的系統鑰匙圈。'),
            _field('url', '網址', 'https://…/v1'),
            _field('model', '模型名稱', '例如 llama3'),
            _field('key', '金鑰（可不填）', '', secret: true),
            _field('name', '顯示名稱（可不填）', ''),
          ],
        'acp' => [
            dimRow('支援 ACP 的 AI 指令，例如 agy acp。'),
            _field('command', '指令', '例如 agy acp'),
            _field('name', '顯示名稱（可不填）', ''),
          ],
        _ => [],
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: chatPrefs,
        builder: (context, _) {
          if (!chatPrefs.loaded) {
            Bridge.send({'cmd': 'chat_get'});
            return const SizedBox();
          }
          if (_waitAdd != null && chatPrefs.seq > _waitAdd!) {
            if (chatPrefs.error == null) {
              _adding = '';
              _form.clear();
            }
            _waitAdd = null;
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (chatPrefs.error != null)
              Padding(padding: const EdgeInsets.only(bottom: 10), child: t(chatPrefs.error!, style: body.copyWith(color: p.bad))),
            h2('AI 帳號', first: true),
            const _Accounts(),
            h2('聊天來源'),
            Card2([for (final s in chatPrefs.sources) _row(s)]),
            h2('新增來源'),
            Card2([
              R([
                gt('要接哪一種？', '新增後會出現在聊天視窗的左邊和「要跟哪個 AI 聊？」裡。'),
                Seg(const ['SSH 遠端', 'AI 網址', 'ACP 指令'], _adding.isEmpty ? null : ['ssh', 'api', 'acp'].indexOf(_adding), (i) {
                  _adding = ['ssh', 'api', 'acp'][i];
                  _form.clear();
                  chatPrefs.refresh();
                }),
              ]),
              ..._addForm(),
              if (_adding.isNotEmpty)
                R(main: MainAxisAlignment.end, [
                  Btn('取消', () {
                    _adding = '';
                    _form.clear();
                    chatPrefs.refresh();
                  }),
                  Btn('新增', () {
                    Bridge.send({'cmd': 'chat_add', 'source': {'kind': _adding, ..._form}});
                    _waitAdd = chatPrefs.seq; // 成功才清空，失敗時留著讓使用者改
                  }, kind: BtnKind.main),
                ]),
            ]),
          ]);
        },
      );
}

// ───────────────────────── 聊天：模型與權限 ─────────────────────────

const _models = [(null, '跟 Claude Code 一樣'), ('opus', 'Opus'), ('sonnet', 'Sonnet'), ('haiku', 'Haiku'), ('fable', 'Fable')];
const _efforts = [(null, '跟 Claude Code 一樣'), ('low', '低'), ('medium', '中'), ('high', '高'), ('xhigh', '很高'), ('max', '最高')];
const _modes = [
  (null, '照 Claude Code 的設定'),
  ('manual', '每次都問我'),
  ('acceptEdits', '自動接受修改檔案'),
  ('plan', '只規劃、不動手'),
  ('auto', '自動判斷'),
];

class ChatModelPage extends StatelessWidget {
  const ChatModelPage({super.key});

  void _save({String? model, String? effort, String? mode}) => Bridge.send({
        'cmd': 'chat_defaults',
        'model': model ?? chatPrefs.model,
        'effort': effort ?? chatPrefs.effort,
        'mode': mode ?? chatPrefs.mode,
      });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: chatPrefs,
        builder: (context, _) {
          if (!chatPrefs.loaded) {
            Bridge.send({'cmd': 'chat_get'});
            return const SizedBox();
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Card2([
              R([
                gt('預設模型', '新對話和接著聊時用的模型（Claude Code 才有）。聊天時也可以在輸入框下面臨時換。'),
                Pick([for (final (v, n) in _models) (v ?? '', tr(n), true)], chatPrefs.model ?? '', (v) => _save(model: v)),
              ]),
              R([
                gt('思考強度', '越高想得越久、越仔細。'),
                Pick([for (final (v, n) in _efforts) (v ?? '', tr(n), true)], chatPrefs.effort ?? '', (v) => _save(effort: v)),
              ]),
            ]),
            h2('權限'),
            Card2([
              R([
                gt('AI 要改檔案或執行指令時', '「每次都問我」最安全：聊天視窗會跳出卡片讓你按允許或拒絕。'),
                Pick([for (final (v, n) in _modes) (v ?? '', tr(n), true)], chatPrefs.mode ?? '', (v) => _save(mode: v)),
              ]),
              dimRow('不提供「完全略過權限」，避免 AI 在你不知道的時候改掉重要的東西。'),
            ]),
          ]);
        },
      );
}

// ───────────────────────── 外觀（顏色全部視窗共用，其他是聊天視窗的） ─────────────────────────

/// 聊天視窗現在是不是深色：有選配色方案照方案，沒有就照淺色／深色／跟系統
bool get _chatDark => schemes[C['chat_scheme']]?.dark ?? switch ('${C['chat_theme'] ?? 'system'}') { 'dark' => true, 'light' => false, _ => p.dark };

/// 配色方案：一格一格，直接用那個方案的背景、文字、泡泡、程式碼顏色畫出來
class _SchemeGrid extends StatelessWidget {
  // ignore: prefer_const_constructors_in_immutables
  _SchemeGrid();

  Widget _sample(Scheme s) {
    TextStyle st(Color c, [double size = 11.5]) => TextStyle(fontSize: size, color: c, height: 1.3, fontFamilyFallback: fonts);
    return Container(
      color: s.bg,
      padding: const EdgeInsets.all(8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(color: s.bubble, borderRadius: BorderRadius.circular(8)),
            child: Text(tr('你好'), style: st(s.ink), maxLines: 1),
          ),
        ),
        const SizedBox(height: 3),
        Text(tr('文字預覽'), style: st(s.ink), maxLines: 1, overflow: TextOverflow.clip, softWrap: false),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(color: s.code, borderRadius: BorderRadius.circular(5)),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: 'let ', style: TextStyle(color: s.kw)),
              const TextSpan(text: 'x = '),
              TextSpan(text: '"hi"', style: TextStyle(color: s.str)),
            ]),
            textDirection: TextDirection.ltr,
            style: st(s.ink, 10.5),
            maxLines: 1,
            softWrap: false,
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = schemes.containsKey(C['chat_scheme']) ? '${C['chat_scheme']}' : '';
    final theme = '${C['chat_theme'] ?? 'system'}';
    Widget cell(String name, bool on, Widget sample, VoidCallback pick) => Semantics(
          button: true,
          selected: on,
          label: tr(name),
          excludeSemantics: true,
          child: Tap(
            onTap: pick,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                height: 88,
                padding: EdgeInsets.all(on ? 0 : 1), // 框變粗時裡面不要跟著縮
                foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: on ? p.blue : p.edge, width: on ? 2.5 : 1)),
                child: ClipRRect(borderRadius: BorderRadius.circular(10), child: sample),
              ),
              const SizedBox(height: 4),
              Text(tr(name), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: on ? boldS.copyWith(color: p.blue) : body),
            ]),
          ),
        );
    Widget base(String name, String key, Widget sample) => cell(name, scheme.isEmpty && theme == key, sample, () {
          C['chat_scheme'] = '';
          _set('chat_theme', key);
        });
    final cells = [
      // 跟系統：左半淺色、右半深色
      base('跟系統', 'system', Row(children: [Expanded(child: _sample(plainLight)), Expanded(child: _sample(plainDark))])),
      base('淺色', 'light', _sample(plainLight)),
      base('深色', 'dark', _sample(plainDark)),
      for (final e in schemes.entries) cell(e.value.name, scheme == e.key, _sample(e.value), () => _set('chat_scheme', e.key)),
    ];
    return LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final n = box.maxWidth >= 480 ? 4 : 3;
      final w = ((box.maxWidth - gap * (n - 1)) / n).floorToDouble();
      return Wrap(spacing: gap, runSpacing: 12, children: [for (final c in cells) SizedBox(width: w, child: c)]);
    });
  }
}

class ChatLookPage extends StatelessWidget {
  const ChatLookPage({super.key});
  @override
  Widget build(BuildContext context) {
    final font = (C['chat_font'] as num? ?? 14).toDouble();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      h2('配色方案'),
      Card2([
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            t('聊天視窗和設定視窗的顏色會一起換。', style: dimS),
            const SizedBox(height: 10),
            // 不能 const：設定一改就要重畫
            _SchemeGrid(),
          ]),
        ),
      ]),
      if (hasChat) ..._chatRows(font),
    ]);
  }

  List<Widget> _chatRows(double font) => [
      h2('聊天視窗'),
      Card2([
        slideRow('內容寬度', 'chat_width', 560, 1400, 760, step: 20, unit: ' pt'),
      ]),
      h2('文字'),
      Card2([
        R([
          SizedBox(width: 90, child: t('文字大小', style: boldS)),
          Expanded(
            child: Slide(value: font, min: 12, max: 20, step: 1, onChanged: (v) {
              C['chat_font'] = v.round();
              model.changed();
            }, onEnd: (v) => _set('chat_font', v.round())),
          ),
          SizedBox(width: 54, child: Text('${font.round()}', textAlign: TextAlign.right, style: body)),
          Btn('還原', font == 14 ? null : () => _set('chat_font', 14)),
        ]),
        FutureBuilder(
          future: Win.fonts(),
          builder: (context, snap) {
            final list = snap.data ?? const <String>[];
            Widget pick(String name, String key, String def, [String? desc]) => R([
                  gt(name, desc),
                  Pick([('', tr(def), true), for (final f in list) (f, f, true)], '${C[key] ?? ''}', (v) => _set(key, v), width: 240),
                ]);
            return Column(children: [
              pick('字體', 'chat_font_family', '系統字體'),
              pick('備用字體', 'chat_fallback_font', '不用', '字體裡沒有的字（例如中文、表情符號）改用這個。'),
              pick('程式碼字體', 'chat_code_font', '預設（Menlo／Consolas）'),
            ]);
          },
        ),
        slideRow('程式碼大小', 'chat_code_scale', 70, 150, 100, step: 5, unit: '%'),
        R([
          gt('粗細'),
          Seg(const ['細', '標準', '中等', '半粗', '粗'], [300, 400, 500, 600, 700].indexOf((C['chat_font_weight'] as num? ?? 400).toInt()).clamp(0, 4),
              (i) => _set('chat_font_weight', [300, 400, 500, 600, 700][i])),
        ]),
        R([
          gt('粗體的粗細', '標題、表格第一欄和 **粗體** 用的粗細。'),
          Seg(const ['中等', '半粗', '粗', '特粗', '最粗'], [500, 600, 700, 800, 900].indexOf((C['chat_bold_weight'] as num? ?? 600).toInt()).clamp(0, 4),
              (i) => _set('chat_bold_weight', [500, 600, 700, 800, 900][i])),
        ]),
        R([
          gt('連字', '字體有支援時，把 => != 這類符號合成一個字。'),
          Sw(C['chat_ligatures'] != false, (v) => _set('chat_ligatures', v)),
        ]),
        slideRow('行高', 'chat_line_height', 80, 200, 100, step: 5, unit: '%'),
        slideRow('字距', 'chat_letter_spacing', -10, 30, 0),
        slideRow('段落間距', 'chat_para', 50, 250, 100, step: 10, unit: '%'),
      ]),
      h2('預覽'),
      // 不能 const：設定一改就要重畫
      _TextPreview(),
      h2('背景圖'),
      _BgCard(),
    ];
}

// ───────────────────────── 聊天：聊天寵物（要裝桌面寵物） ─────────────────────────

class ChatPetPage extends StatelessWidget {
  const ChatPetPage({super.key});

  List<Widget> _rows() => [
        ChatMock(pet: true),
        Card2([
          R([
            gt('在聊天視窗角落顯示', '人物會跟著 AI 的狀態動：工作中、等你回答、做完了。'),
            Sw(C['chat_pet'] == true, (v) => _set('chat_pet', v)),
          ]),
          R([
            gt('哪個角落'),
            Seg(const ['右下', '左下', '右上', '左上'], ['br', 'bl', 'tr', 'tl'].indexOf('${C['chat_pet_corner'] ?? 'br'}').clamp(0, 3),
                (i) => _set('chat_pet_corner', ['br', 'bl', 'tr', 'tl'][i])),
          ]),
          slideRow('大小', 'chat_pet_size', 48, 160, 96, step: 4, unit: ' pt'),
          dimRow('最多佔聊天視窗短邊的四分之一。人物會留在自己的位置，不會擋到對話和輸入框；新對話和剛打開的畫面不顯示。'),
        ]),
      ];

  // 沒裝桌面寵物：上面放提示，下面整塊反白、點不到
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!hasPet) ...[needInstall('桌面寵物'), const SizedBox(height: 10)],
        IgnorePointer(
          ignoring: !hasPet,
          child: Opacity(opacity: hasPet ? 1 : .4, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _rows())),
        ),
      ]);
}

// ───────────────────────── 聊天：快速提問（點桌面寵物跳出來的，要裝桌面寵物） ─────────────────────────

class ChatQuickPage extends StatelessWidget {
  const ChatQuickPage({super.key});

  List<Widget> _rows() => [
        const _QuickMock(),
        const SizedBox(height: 14),
        const _QuickCard(),
        h2('視窗'),
        Card2([
          // 沒裝桌面寵物：快速提問只能從選單列／工作列圖示叫出來，一定在螢幕中間
          if (hasPet)
            R([
              gt('出現的位置'),
              Seg(const ['人物上方', '螢幕中間'], C['quick_place'] == 'center' ? 1 : 0, (i) => _set('quick_place', i == 1 ? 'center' : 'pet')),
            ]),
          R([gt('點到外面就關閉', 'AI 還在回答時關掉也沒關係，回答會存在對話紀錄裡。'), Sw(C['quick_autoclose'] != false, (v) => _set('quick_autoclose', v))]),
          R([gt('彈出動畫', '打開、思考中、展開成回答面板的動畫。'), Sw(C['quick_anim'] != false, (v) => _set('quick_anim', v))]),
        ]),
      ];

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _rows());
}

/// 快速提問的示意圖：桌面上的人物，頭上（或螢幕中間）浮著輸入框和提示卡
class _QuickMock extends StatelessWidget {
  const _QuickMock();
  @override
  Widget build(BuildContext context) {
    final center = !hasPet || C['quick_place'] == 'center'; // 沒裝桌面寵物：只能從選單列叫出來，在螢幕中間
    Widget glass(double w, double h, double r, Widget child) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(r),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE0101012), Color(0x99303036)]),
            border: Border.all(color: Colors.white.withValues(alpha: .18)),
          ),
          child: child,
        );
    final bar = Column(mainAxisSize: MainAxisSize.min, children: [
      glass(190, 22, 11, Row(children: [
        const SizedBox(width: 10),
        Expanded(child: Text(tr('問點什麼…'), style: TextStyle(fontSize: 9, color: Colors.white.withValues(alpha: .5)))),
        Icon(Icons.mic_none_rounded, size: 11, color: Colors.white.withValues(alpha: .7)),
        const SizedBox(width: 6),
      ])),
      const SizedBox(height: 4),
      glass(190, 54, 12, Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.auto_awesome, size: 13, color: Colors.white.withValues(alpha: .85)),
        const SizedBox(height: 3),
        Text(tr('開新的對話'), style: TextStyle(fontSize: 8, color: Colors.white.withValues(alpha: .75))),
      ])),
    ]);
    final pet = ClipRRect(borderRadius: BorderRadius.circular(6), child: Pic(clip('${model.state('idle')?['character'] ?? 'goku'}', 'idle'), width: 56, height: 56));
    return Card2([
      Padding(
        padding: const EdgeInsets.all(12),
        child: Container(
          height: 210,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xff6b7fa8), Color(0xffb59a7a)]),
          ),
          child: Stack(children: [
            if (hasPet) Positioned(right: 30, bottom: 12, child: pet),
            if (center) Center(child: bar) else Positioned(right: 14, bottom: 12 + 56 + 6, child: bar),
          ]),
        ),
      ),
    ]);
  }
}

/// 文字預覽：用聊天視窗真正的排版畫範例，分「對話／Markdown／程式碼／表格」四種
class _TextPreview extends StatefulWidget {
  // ignore: prefer_const_constructors_in_immutables
  _TextPreview();
  @override
  State<_TextPreview> createState() => _TextPreviewState();
}

class _TextPreviewState extends State<_TextPreview> {
  int tab = 0;
  static const _samples = [
    ('幫我整理今天的待辦', '好的！今天有三件事：\n\n1. 回覆客戶的信\n2. 修好**登入**的錯誤\n3. 準備明天的會議\n\n> 記得先處理最急的那一件。'),
    ('介紹一下 Markdown', '## 標題\n這是一段**粗體**、*斜體*和`行內程式碼`的文字，網址會變成連結：https://example.com\n\n- 清單項目一\n- 清單項目二\n\n---\n> 引言文字會用灰色顯示。'),
    ('寫一個 Rust 函式', '這是一個簡單的例子：\n\n```rust\nfn greet(name: &str) -> String {\n    // 打招呼\n    let n = 42;\n    if n != 0 { format!("Hello, {name}! {n}") } else { String::new() }\n}\n```\n連字字體會把 `->`、`!=` 合成一個符號。'),
    ('比較兩種玻璃', '| 效果 | 記憶體 | 折射 |\n|---|---|---|\n| 完整 Liquid Glass | 較多 | 有 |\n| 霧面玻璃 | 較少 | 沒有 |'),
  ];

  @override
  Widget build(BuildContext context) {
    syncChatLook(C, p.dark);
    final (user, reply) = _samples[tab];
    return Card2([
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Center(child: Seg(const ['對話', 'Markdown', '程式碼', '表格'], tab, (i) => setState(() => tab = i))),
      ),
      Padding(
        padding: const EdgeInsets.all(12),
        child: ChatPreview(user: tr(user), reply: tr(reply)),
      ),
    ]);
  }
}

/// 點人物跳出來的快速提問：問題要送去哪（接著某段對話，或開新的對話：哪個 AI、哪個資料夾）
class _QuickCard extends StatelessWidget {
  const _QuickCard();
  static bool _asked = false;

  @override
  Widget build(BuildContext context) {
    // 每次打開這頁重新讀一次（清單可能變了）
    if (!_asked) {
      _asked = true;
      Bridge.send({'cmd': 'quick_list'});
      if (!chatPrefs.loaded) Bridge.send({'cmd': 'chat_get'});
      Future.delayed(const Duration(seconds: 5), () => _asked = false);
    }
    return ListenableBuilder(
      listenable: Listenable.merge([quickList, chatPrefs, model]),
      builder: (context, _) {
        final q = quickList.value ?? const {};
        final session = C['quick_target'] == 'session';
        final sessions = List<Map>.from(q['sessions'] as List? ?? const []);
        final src = '${C['quick_source'] ?? ''}';
        final recent = ((q['recent'] as Map?)?[src.isEmpty ? 'local-claude' : src] as List?)?.cast<String>() ?? const <String>[];
        final cwd = '${C['quick_cwd'] ?? ''}';
        String short(String d) => d.split(RegExp(r'[/\\]')).where((x) => x.isNotEmpty).lastOrNull ?? d;
        return Card2([
          R([
            gt('問題送去哪裡', hasPet ? '點桌面寵物會跳出像 Siri 一樣的輸入框，回答也顯示在半透明的小視窗裡；按右上角的放大會在聊天視窗打開同一段對話。' : '點選單列（Windows 是工作列）的 Kumohane AI 圖示會跳出像 Siri 一樣的輸入框，回答也顯示在半透明的小視窗裡；按右上角的放大會在聊天視窗打開同一段對話。'),
          ]),
          R([
            gt('方式'),
            Seg(const ['開新的對話', '接著指定的對話'], session ? 1 : 0, (i) => _set('quick_target', i == 1 ? 'session' : 'new')),
          ]),
          if (session)
            R([
              gt('哪段對話', sessions.isEmpty ? '還沒有對話紀錄。' : null),
              Pick([
                for (final x in sessions) ('${x['id']}', '${x['title']}'.isEmpty ? tr('（沒有標題）') : '${x['title']}', true),
              ], '${C['quick_session'] ?? ''}', (v) => _set('quick_session', v), hint: tr('選一段對話'), width: 300),
            ])
          else ...[
            R([
              gt('用哪個 AI'),
              Pick([
                ('', tr('上次用的'), true),
                for (final x in chatPrefs.sources) ('${x['id']}', tr('${x['name']}'), true),
              ], src, (v) {
                C['quick_cwd'] = '';
                _set('quick_source', v);
              }, width: 260),
            ]),
            R([
              gt('專案位置'),
              Pick([
                ('', tr('上次用的'), true),
                for (final d in {...recent, if (cwd.isNotEmpty) cwd}) (d, short(d), true),
                ('\u0000pick', tr('選擇其他資料夾…'), true),
              ], cwd, (v) async {
                if (v == '\u0000pick') {
                  final d = await getDirectoryPath();
                  if (d != null) _set('quick_cwd', d);
                } else {
                  _set('quick_cwd', v);
                }
              }, width: 260),
            ]),
          ],
        ]);
      },
    );
  }
}

/// 背景圖：預覽（拖動調位置）、選圖、透明度、怎麼放、放大、模糊
class _BgCard extends StatelessWidget {
  const _BgCard();

  /// 預覽上的範例對話（跟聊天視窗一樣的顏色和字體）
  Widget _sample(double k) {
    final dark = _chatDark;
    final ink = dark ? Colors.white : const Color(0xff1d1d1f);
    final fam = '${C['chat_font_family'] ?? ''}';
    final st = TextStyle(fontSize: 14 * k * ((C['chat_font'] as num? ?? 14) / 14), color: ink, height: 1.5, fontFamily: fam.isEmpty ? null : fam, fontFamilyFallback: fonts);
    return Padding(
      padding: EdgeInsets.all(26 * k),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14 * k, vertical: 8 * k),
            decoration: BoxDecoration(color: dark ? const Color(0xff3a3a3c) : const Color(0xffefeff1), borderRadius: BorderRadius.circular(16 * k)),
            child: Text(tr('幫我整理今天的待辦'), style: st),
          ),
        ),
        SizedBox(height: 12 * k),
        Text(tr('好的！今天有三件事：'), style: st),
        Text(tr('1. 回覆客戶的信　2. 修好登入的錯誤　3. 準備明天的會議'), style: st),
      ]),
    );
  }

  static const _fits = ['cover', 'contain', 'fill', 'center', 'tile'];

  @override
  Widget build(BuildContext context) {
    final path = '${C['chat_bg'] ?? ''}';
    final has = path.isNotEmpty && File(path).existsSync();
    double n(String k, num d) => (C[k] as num? ?? d).toDouble();
    final fit = '${C['chat_bg_fit'] ?? 'cover'}';
    return Card2([
      Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(builder: (context, box) {
          // 預覽：跟聊天視窗差不多的比例，不要太高
          final h = math.min(box.maxWidth * 10 / 16, 230.0), w = h * 16 / 10;
          return Center(child: GestureDetector(
            // 在預覽上拖動：移動背景的位置（等於裁切哪一塊）
            onPanUpdate: has
                ? (d) {
                    C['chat_bg_x'] = (n('chat_bg_x', 0) - d.delta.dx / w * 200).clamp(-100, 100).round();
                    C['chat_bg_y'] = (n('chat_bg_y', 0) - d.delta.dy / h * 200).clamp(-100, 100).round();
                    model.changed();
                  }
                : null,
            onPanEnd: has ? (_) => model.save() : null,
            child: MouseRegion(
              cursor: has ? SystemMouseCursors.move : MouseCursor.defer,
              child: Container(
                width: w,
                height: h,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: _chatDark ? const Color(0xff1e1e1f) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.edge),
                ),
                child: has
                    ? Stack(fit: StackFit.expand, children: [
                        ChatBg(
                        path: path,
                        opacity: n('chat_bg_opacity', 35) / 100,
                        fit: fit,
                        zoom: n('chat_bg_zoom', 100) / 100,
                        x: n('chat_bg_x', 0) / 100,
                        y: n('chat_bg_y', 0) / 100,
                        blur: n('chat_bg_blur', 0) * w / 900, // 預覽比較小，模糊跟著縮
                      ),
                        // 示意：文字蓋在背景上看起來的樣子
                        IgnorePointer(child: _sample(w / 900)),
                      ])
                    : Center(child: t('還沒有背景圖', style: dimS)),
              ),
            ),
          ));
        }),
      ),
      R([
        gt('圖片', has ? '在上面的預覽拖動可以調整位置。' : 'PNG、JPG、GIF、WebP，最多 30 MB。'),
        Btn('選擇圖片…', () async {
          final f = await openFile(acceptedTypeGroups: [XTypeGroup(label: tr('圖片'), extensions: const ['png', 'jpg', 'jpeg', 'gif', 'webp'])]);
          if (f != null) Bridge.send({'cmd': 'chat_bg', 'path': f.path});
        }),
        if (has) Btn('拿掉', () => Bridge.send({'cmd': 'chat_bg', 'path': null}), kind: BtnKind.bad),
      ]),
      if (has) ...[
        slideRow('不透明度', 'chat_bg_opacity', 0, 100, 35, unit: '%'),
        R([
          gt('怎麼放'),
          Seg(const ['填滿裁切', '完整顯示', '拉伸', '原尺寸', '並排'], _fits.indexOf(fit).clamp(0, 4), (i) => _set('chat_bg_fit', _fits[i])),
        ]),
        if (fit != 'fill') slideRow('放大', 'chat_bg_zoom', 100, 400, 100, step: 5, unit: '%'),
        slideRow('模糊', 'chat_bg_blur', 0, 30, 0),
        R([
          gt('位置', '水平 ${n('chat_bg_x', 0).round()}、垂直 ${n('chat_bg_y', 0).round()}（0 是正中間）'),
          Btn('置中', n('chat_bg_x', 0) == 0 && n('chat_bg_y', 0) == 0
              ? null
              : () {
                  C['chat_bg_x'] = 0;
                  _set('chat_bg_y', 0);
                }),
        ]),
      ],
      if (chatPrefs.error != null && chatPrefs.error!.contains('圖片'))
        Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: t(chatPrefs.error!, style: body.copyWith(color: p.bad))),
    ]);
  }
}

// ───────────────────────── 聊天：快捷鍵與語音 ─────────────────────────

/// 可以選的快捷鍵（左邊存起來的寫法，右邊顯示的樣子）
List<(String, String, bool)> get _hotkeys {
  final mac = model.mac;
  return [
    ('Alt+Space', mac ? '⌥ Space' : 'Alt + Space', true),
    ('Alt+Shift+Space', mac ? '⌥⇧ Space' : 'Alt + Shift + Space', true),
    ('Control+Space', mac ? '⌃ Space' : 'Ctrl + Space', true),
    ('Control+Alt+Space', mac ? '⌃⌥ Space' : 'Ctrl + Alt + Space', true),
    ('Super+Shift+Space', mac ? '⌘⇧ Space' : 'Win + Shift + Space', true),
    ('Alt+KeyK', mac ? '⌥ K' : 'Alt + K', true),
  ];
}

const _speech = [('', '跟系統一樣'), ('zh-TW', '繁體中文'), ('ja-JP', '日本語'), ('en-US', 'English')];

class ChatKeysPage extends StatelessWidget {
  const ChatKeysPage({super.key});
  @override
  Widget build(BuildContext context) {
    final mac = model.mac;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card2([
        R([gt('用快捷鍵打開聊天', '在任何程式裡都能叫出聊天視窗。'), Sw(C['hotkey'] != false, (v) => _set('hotkey', v))]),
        R([
          gt('快捷鍵', '被別的程式用掉時會沒反應，換一個就好。'),
          Pick(_hotkeys, '${C['hotkey_keys'] ?? 'Alt+Space'}', (v) => _set('hotkey_keys', v)),
        ]),
      ]),
      h2('送出訊息'),
      Card2([
        R([
          gt('送出鍵', C['send_key'] == 'mod_enter' ? 'Enter 換行，${mac ? '⌘' : 'Ctrl'} + Enter 送出。' : 'Enter 送出，Shift + Enter 換行。'),
          Seg(['Enter', mac ? '⌘ + Enter' : 'Ctrl + Enter'], C['send_key'] == 'mod_enter' ? 1 : 0, (i) => _set('send_key', i == 0 ? 'enter' : 'mod_enter')),
        ]),
      ]),
      h2('語音輸入'),
      Card2([
        R([
          gt('辨識的語言', '按輸入框右邊的麥克風說話時用。'),
          Pick([for (final (v, n) in _speech) (v, tr(n), true)], '${C['speech_lang'] ?? ''}', (v) => _set('speech_lang', v)),
        ]),
      ]),
    ]);
  }
}


// ───────────────────────── 聊天視窗的示意圖 ─────────────────────────

/// 縮小的聊天視窗：背景圖、範例對話（用設定的字體）、輸入框；pet＝角落放人物（跟聊天視窗一樣不擋東西）
class ChatMock extends StatelessWidget {
  final bool pet;
  const ChatMock({super.key, this.pet = false});

  @override
  Widget build(BuildContext context) {
    double n(String k, num d) => (C[k] as num? ?? d).toDouble();
    final dark = _chatDark;
    final ink = dark ? Colors.white : const Color(0xff1d1d1f);
    final bgPath = '${C['chat_bg'] ?? ''}';
    final hasBg = bgPath.isNotEmpty && File(bgPath).existsSync();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LayoutBuilder(builder: (context, box) {
        // 照 900×560 的聊天視窗縮小
        final w = math.min(box.maxWidth, 560.0), h = w * 560 / 900, k = w / 900;
        final fam = '${C['chat_font_family'] ?? ''}';
        final wt = FontWeight.values[((n('chat_font_weight', 400) ~/ 100) - 1).clamp(0, 8)];
        TextStyle st(double size, {Color? c}) => TextStyle(
              fontSize: size * k * n('chat_font', 14) / 14,
              color: c ?? ink,
              fontWeight: wt,
              height: 1.5 * n('chat_line_height', 100) / 100,
              letterSpacing: n('chat_letter_spacing', 0) / 10 * k,
              fontFamily: fam.isEmpty ? null : fam,
              fontFamilyFallback: fonts,
            );
        final petSize = math.min(n('chat_pet_size', 96), 560 * .25) * k;
        final corner = '${C['chat_pet_corner'] ?? 'br'}';
        final right = corner.endsWith('r'), bottom = corner.startsWith('b');
        final pad = pet ? petSize + 28 * k : 0.0;
        final who = model.state('idle')?['character'] ?? 'goku';
        return Center(
          child: Container(
            width: w,
            height: h,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: dark ? const Color(0xff1e1e1e) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.edge),
              boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 12, offset: Offset(0, 4))],
            ),
            child: Stack(children: [
              if (hasBg)
                Positioned.fill(
                  child: ChatBg(
                    path: bgPath,
                    opacity: n('chat_bg_opacity', 35) / 100,
                    fit: '${C['chat_bg_fit'] ?? 'cover'}',
                    zoom: n('chat_bg_zoom', 100) / 100,
                    x: n('chat_bg_x', 0) / 100,
                    y: n('chat_bg_y', 0) / 100,
                    blur: n('chat_bg_blur', 0) * k,
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(28 * k + (right ? 0 : pad), 26 * k, 28 * k + (right ? pad : 0), 18 * k),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 14 * k, vertical: 8 * k),
                      decoration: BoxDecoration(color: dark ? const Color(0xff3a3a3c) : const Color(0xffefeff1), borderRadius: BorderRadius.circular(16 * k)),
                      child: Text(tr('幫我整理今天的待辦'), style: st(14)),
                    ),
                  ),
                  SizedBox(height: 14 * k),
                  Text(tr('好的！今天有三件事：'), style: st(14)),
                  Text(tr('1. 回覆客戶的信　2. 修好登入的錯誤　3. 準備明天的會議'), style: st(14)),
                  SizedBox(height: 8 * k),
                  Container(
                    padding: EdgeInsets.all(10 * k),
                    decoration: BoxDecoration(color: dark ? const Color(0xff2c2c2e) : const Color(0xfff5f5f7), borderRadius: BorderRadius.circular(8 * k)),
                    child: Text('git commit -m "fix login"', style: st(12).copyWith(fontFamily: '${C['chat_code_font'] ?? ''}'.isEmpty ? (Platform.isWindows ? 'Consolas' : 'Menlo') : '${C['chat_code_font']}')),
                  ),
                  const Spacer(),
                  Container(
                    height: 34 * k,
                    padding: EdgeInsets.symmetric(horizontal: 14 * k),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: dark ? const Color(0x22ffffff) : const Color(0xccffffff),
                      borderRadius: BorderRadius.circular(17 * k),
                      border: Border.all(color: dark ? const Color(0x33ffffff) : const Color(0x22000000)),
                    ),
                    child: Text(tr('傳訊息給 Claude Code…'), style: st(13, c: ink.withValues(alpha: .4))),
                  ),
                ]),
              ),
              if (pet)
                Positioned(
                  right: right ? 14 * k : null,
                  left: right ? null : 14 * k,
                  bottom: bottom ? 14 * k : null,
                  top: bottom ? null : 14 * k,
                  width: petSize,
                  height: petSize,
                  child: Pic(clip('$who', 'idle'), width: petSize, height: petSize),
                ),
            ]),
          ),
        );
      }),
    );
  }
}
