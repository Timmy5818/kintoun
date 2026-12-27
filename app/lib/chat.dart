// 聊天視窗的畫面。AI 由 Rust 的管家（src/chat/）負責跑，這裡只顯示和把操作傳回去。
// macOS：側欄（對話清單）和上方工具列是系統元件（MainFlutterWindow.swift 的 ChatWindowParts），
// 這裡只畫右邊的對話，清單資料透過 goku/chat 交給系統側欄。
import 'dart:async';
import 'dart:math' as math;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'bridge.dart';
import 'glass.dart';
import 'schemes.dart';
import 'glass_menu.dart';
import 'i18n.dart' show tr;
import 'i18n.dart' as i18n;
import 'menu.dart';
import 'ui.dart';
import 'win_frame.dart';
import 'clock.dart';

part 'quick.dart';

const _native = MethodChannel('goku/chat');

/// macOS 用系統的側欄、工具列；Windows（或測試時設 KINTOUN_FLUTTER_SIDEBAR）用 Flutter 自己畫
bool get nativeUi => Platform.isMacOS && Platform.environment['KINTOUN_FLUTTER_SIDEBAR'] == null;

/// 上面被系統工具列蓋住的高度
double get topPad => nativeUi ? 52 : 0;

final navKey = GlobalKey<NavigatorState>();
Process? _sayProc;

/// 呼叫視窗那邊的功能；Windows 上沒有的，用 Flutter 或系統指令做
Future<dynamic> _call(String m, [dynamic a]) async {
  if (nativeUi) return _native.invokeMethod(m, a);
  switch (m) {
    case 'sessions':
      chat.side = List<Map>.from(a['sources'] as List);
      chat.notify();
      return null;
    case 'title':
      chat.notify();
      return null;
    case 'menu':
      return _flutterMenu((a['items'] as List).cast<String>(), Offset((a['x'] as num).toDouble(), (a['y'] as num).toDouble()), a['checked'] as int? ?? -1);
    case 'prompt':
      return _promptDialog('${a['title']}', '${a['value'] ?? ''}');
  }
  if (Platform.isMacOS) return _native.invokeMethod(m, a); // 測試模式：其他還是交給 macOS
  switch (m) {
    case 'pickFolder':
      return getDirectoryPath();
    case 'clearFind' || 'appearance':
      return null;
    case 'pickFiles':
      final fs = await openFiles(
          acceptedTypeGroups: a == 'images' ? [XTypeGroup(label: tr('圖片'), extensions: ['png', 'jpg', 'jpeg', 'gif', 'webp', 'heic'])] : const []);
      return fs.isEmpty ? null : fs.map((f) => f.path).toList();
    case 'focus':
      return const MethodChannel('goku/win').invokeMethod('focus');
    case 'open':
      // 只打開網址（回覆裡的連結可能是 file:、exe 之類，點了會執行程式）
      final u = Uri.tryParse('$a');
      if (u == null || !(u.isScheme('http') || u.isScheme('https'))) return null;
      return Process.start('rundll32', ['url.dll,FileProtocolHandler', u.toString()]);
    case 'openFolder':
      if (!Directory('$a').existsSync()) return null;
      return Process.start('explorer', ['$a']);
    case 'speak':
      _sayProc?.kill();
      _sayProc = null;
      final t = '${a['text']}';
      if (t.isEmpty) return null;
      // Windows 內建的語音（System.Speech）
      final ps = 'Add-Type -AssemblyName System.Speech; \$s = New-Object System.Speech.Synthesis.SpeechSynthesizer; \$s.Speak([Console]::In.ReadToEnd())';
      final p = await Process.start('powershell', ['-NoProfile', '-Command', ps]);
      _sayProc = p;
      p.stdin.write(t);
      await p.stdin.close();
      p.exitCode.then((_) {
        if (_sayProc == p) {
          _sayProc = null;
          chat.speaking = null;
          chat.notify();
        }
      });
      return null;
    case 'dictate':
      chat.toast.value = tr('按 Win + H 開始語音輸入');
      return null;
    case 'compact':
      if (a == false) return null;
      final m = a is Map ? a : const {'w': 460, 'h': 620};
      return const MethodChannel('goku/win')
          .invokeMethod('fit', {'w': (m['w'] as num).toDouble(), 'h': (m['h'] as num).toDouble(), 'minW': 360.0, 'minH': 400.0, 'zoom': 1.0});
  }
  return null;
}

Future<int> _flutterMenu(List<String> items, Offset at, int checked) async {
  final ctx = navKey.currentContext;
  if (ctx == null) return -1;
  final r = await showGlassMenu<int>(
    context: ctx,
    anchor: Rect.fromLTWH(at.dx, at.dy - 3, 1, 1),
    dark: p.dark,
    items: [
      for (var i = 0; i < items.length; i++)
        if (items[i] == '-')
          const GlassMenuItem.divider()
        else
          GlassMenuItem<int>(i, tr(items[i]), checked: i == checked, danger: items[i].startsWith('刪除')),
    ],
  );
  return r ?? -1;
}

Future<String?> _promptDialog(String title, String value, {String ok = '好'}) async {
  final ctx = navKey.currentContext;
  if (ctx == null) return null;
  // 一打開就全選，直接打字就能取代
  final c = TextEditingController(text: value)..selection = TextSelection(baseOffset: 0, extentOffset: value.length);
  final r = await showGlassDialog<String>(
    context: ctx,
    dark: p.dark,
    title: tr(title),
    body: (d) => glassField(c, dark: p.dark, autofocus: true, onSubmitted: (v) => Navigator.pop(d, v)),
    actions: [(tr('取消'), () => null, false, false), (tr(ok), () => c.text, true, false)],
  );
  c.dispose();
  return r?.trim();
}

Future<bool> _confirm(String title, String info, String ok) async {
  final ctx = navKey.currentContext;
  if (ctx == null) return false;
  final r = await showGlassDialog<bool>(
    context: ctx,
    dark: p.dark,
    title: tr(title),
    body: (_) => Text(tr(info)),
    actions: [(tr('取消'), () => false, false, false), (tr(ok), () => true, true, true)],
  );
  return r == true;
}

/// 多欄位表單（新增來源用）
Future<List<String>?> _form(String title, String info, List<(String, String, bool)> fields) async {
  final ctx = navKey.currentContext;
  if (ctx == null) return null;
  final cs = [for (final _ in fields) TextEditingController()];
  final r = await showGlassDialog<bool>(
    context: ctx,
    dark: p.dark,
    title: tr(title),
    body: (_) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(tr(info), style: const TextStyle(fontSize: 12.5)),
      const SizedBox(height: 10),
      for (var i = 0; i < fields.length; i++)
        glassField(cs[i], dark: p.dark, label: tr(fields[i].$1), hint: tr(fields[i].$2), secret: fields[i].$3, autofocus: i == 0),
    ]),
    actions: [(tr('取消'), () => false, false, false), (tr('新增'), () => true, true, false)],
  );
  final out = r == true ? cs.map((c) => c.text.trim()).toList() : null;
  for (final c in cs) {
    c.dispose();
  }
  return out;
}

// ── 資料 ──

class Part {
  final String type; // text | tool
  String text;
  final String id, name;
  final dynamic input;
  bool? ok;
  String? output;
  bool open = false;
  /// 權限詢問：編號與回答（null = 還沒回答）
  int askId = 0;
  String? answer;
  Part.text(this.text) : type = 'text', id = '', name = '', input = null;
  Part.ask(this.askId, this.name, this.input) : type = 'ask', text = '', id = '';
  Part.tool(this.id, this.name, this.input) : type = 'tool', text = '';
  factory Part.from(Map m) {
    if (m['type'] == 'tool') {
      return Part.tool('${m['id']}', '${m['name']}', m['input'])
        ..ok = m['ok'] as bool?
        ..output = m['output'] as String?;
    }
    return Part.text('${m['text'] ?? ''}');
  }
}

class Msg {
  final String role;
  final List<Part> parts;
  /// 這則訊息附的檔案（畫成卡片）
  final List<String> files;
  Msg(this.role, this.parts, [this.files = const []]);
}

class ChatModel extends ChangeNotifier {
  List<Map> sources = [];
  String? id;
  String source = 'local-claude';
  String sourceName = '本機 · Claude Code';
  String title = '';
  String cwd = '';
  String home = '';
  String search = '';
  bool claude = true;
  bool busy = false;
  /// 背景圖與角落的桌面寵物（設定視窗改的）
  String fontFamily = '', codeFont = '', fallbackFont = '', scheme = '';
  int fontWeight = 400, boldWeight = 600;
  /// 快速提問：點到外面就關閉、出現的位置、彈出動畫
  bool quickAutoClose = true, quickAnim = true;
  String quickPlace = 'pet';
  double lineHeight = 1, letterSpacing = 0, codeScale = 1, width = 760, para = 1;
  bool ligatures = true;
  /// 設定視窗的預覽用：聊天的深淺色可能跟設定視窗不一樣
  bool? previewDark;
  String? bg;
  double bgOpacity = .35, bgZoom = 1, bgX = 0, bgY = 0, bgBlur = 0;
  String bgFit = 'cover';
  bool pet = false;
  String petCorner = 'br';
  double petSize = 96;
  final petPaths = <String, String>{};
  final petAsked = <String>{};
  DateTime? doneAt;
  bool opened = false;
  /// 已經載入的第一則在整段對話裡的位置；0 = 全部載入了
  int start = 0;
  bool loadingOlder = false;
  final msgs = <Msg>[];
  /// 模型、思考強度、權限模式（null = Claude Code 預設）
  String? model, effort, mode;
  /// 斜線指令清單、實際用的模型（AI 啟動後才知道）
  List<String> commands = [];
  String realModel = '';
  /// 狀態列：上下文用量、這一輪開始時間／花的時間、Git 分支
  int? used;
  /// 對話中搜尋：關鍵字與找到的訊息
  String find = '';
  /// 開新對話時的選擇器：要用哪個 AI、在哪個專案位置
  bool picking = false;
  /// 輸入框放大（像 Gemini 那樣，長文好編輯）
  bool bigInput = false;
  /// 語音輸入中；開始時輸入框原本的字
  bool listening = false;
  /// 來自設定：深淺色（system／light／dark）、文字大小、送出鍵、語音語言、快捷鍵
  String theme = 'system', sendKey = 'enter', speechLang = '', hotkey = '';
  double font = 14;
  /// 辨識出來的字（邊說邊更新）
  final heard = ValueNotifier<String?>(null);
  List<Msg> found = [];
  DateTime? turnStart;
  int? turnMs;
  String branch = '';
  Timer? ticker;
  /// 正在朗讀的訊息
  Msg? speaking;
  /// Flutter 畫的側欄（Windows）
  List<Map> side = [];
  bool sideHidden = false;
  final collapsed = <String>{};
  /// Git 面板
  bool gitOpen = false;
  Map git = {};
  String? gitDiff, gitPath;
  bool gitBusy = false;
  /// 要一起送出的附件（檔案路徑）
  final files = <String>[];
  /// 下面輸入框要填的字（編輯舊訊息時用）
  final draft = ValueNotifier<String?>(null);
  /// 要把游標放到輸入框（打開對話、開新對話時）；不用 autofocus，免得畫面重建時搶走搜尋框的焦點
  final wantFocus = ValueNotifier<int>(0);
  final toast = ValueNotifier<String?>(null);

  void notify() {
    notifyListeners();
    chatMenu();
  }
}

final chat = ChatModel();

String _base(String p) {
  final s = p.split(RegExp(r'[\\/]')).where((x) => x.isNotEmpty).toList();
  return s.isEmpty ? p : s.last;
}

String _when(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days <= 0) return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  if (days == 1) return tr('昨天');
  if (days < 7) return tr('星期${'一二三四五六日'[d.weekday - 1]}');
  return i18n.monthDay(d.month, d.day);
}

// ───────────────────────── 上方選單列（macOS） ─────────────────────────

bool get _curPinned => chat.sources.any((src) => (src['sessions'] as List).any((s) => s['id'] == chat.id && s['pinned'] == true));

/// 依目前的狀態組選單（有變才會真的重建）
String _menuKey = '';
void chatMenu() {
  if (!nativeUi) return;
  final has = chat.id != null;
  final msgs = chat.msgs.isNotEmpty;
  final key = '${i18n.lang}|$has|$msgs|${chat.opened || chat.picking}|${chat.font}|${chat.gitOpen}|${chat.cwd.isEmpty}|$_curPinned|${chat.busy}';
  if (key == _menuKey) return;
  _menuKey = key;
  _call('menu', [
    appMenu(quitTitle: '關閉聊天視窗'),
    {
      'title': tr('檔案'),
      'items': [
        mi('new', '新對話', key: 'n'),
        mi('newWindow', '在新視窗中打開', key: 'n', mods: ['cmd', 'shift'], enabled: has),
        sepItem,
        mi('attach', '加入檔案…', key: 'o', enabled: chat.opened || chat.picking),
        mi('exportMd', '把對話存成 Markdown…', key: 's', mods: ['cmd', 'shift'], enabled: msgs),
        sepItem,
        mi('addSSH', '新增 SSH 來源…'),
        mi('addAPI', '新增 AI 網址…'),
        mi('addACP', '新增 ACP 指令…'),
        sepItem,
        role('close', '關閉視窗', key: 'w'),
      ],
    },
    editMenu([
      mi('find', '在這段對話中搜尋', key: 'f'),
      mi('search', '搜尋所有對話', key: 'f', mods: ['cmd', 'opt']),
    ]),
    {
      'title': tr('顯示'),
      'items': [
        role('sidebar', '顯示／隱藏側欄', key: 's', mods: ['cmd', 'ctrl']),
        sepItem,
        mi('fontUp', '放大文字', key: '+', enabled: chat.font < 20),
        mi('fontDown', '縮小文字', key: '-', enabled: chat.font > 12),
        mi('fontReset', '實際大小', key: '0', enabled: chat.font != 14),
        sepItem,
        mi('git', 'Git 面板', key: 'g', mods: ['cmd', 'opt'], enabled: has, on: chat.gitOpen),
        mi('reveal', '在 Finder 中顯示專案位置', enabled: chat.cwd.isNotEmpty),
        sepItem,
        role('fullscreen', '進入全螢幕', key: 'f', mods: ['cmd', 'ctrl']),
      ],
    },
    {
      'title': tr('對話'),
      'items': [
        mi('renameTitle', '重新命名…', enabled: has),
        mi('pin', _curPinned ? '取消釘選' : '釘選', enabled: has),
        mi('copyAll', '拷貝整段對話', key: 'c', mods: ['cmd', 'shift'], enabled: msgs),
        sepItem,
        mi('regen', '重新產生回答', key: 'r', enabled: msgs && !chat.busy),
        mi('stop', '停止回答', key: '.', enabled: chat.busy),
        sepItem,
        mi('askDelete', '刪除這段對話…', key: '\u{8}', enabled: has),
      ],
    },
    windowMenu(),
    helpMenu(),
  ]);
}

Future<void> _menuAction(String id) async {
  final url = helpUrl(id);
  if (url != null) {
    _call('open', url);
    return;
  }
  switch (id) {
    case 'settings':
      Bridge.send({'cmd': 'settings'});
    case 'quitAll':
      Bridge.send({'cmd': 'quitAll'});
    case 'newWindow':
      if (chat.id != null) Bridge.send({'cmd': 'window', 'id': chat.id});
    case 'attach':
      final r = await _call('pickFiles', 'files');
      if (r is List) {
        chat.files.addAll(r.cast<String>().where((f) => !chat.files.contains(f)));
        chat.notify();
      }
    case 'exportMd':
      final f = await getSaveLocation(
          suggestedName: '${(chat.title.isEmpty ? 'chat' : chat.title).replaceAll(RegExp(r'[/\\:*?"<>|]'), '_')}.md',
          acceptedTypeGroups: const [XTypeGroup(label: 'Markdown', extensions: ['md'])]);
      if (f != null) {
        File(f.path).writeAsStringSync(_markdown(chat.msgs));
        chat.toast.value = tr('已存檔');
      }
    case 'fontUp' || 'fontDown' || 'fontReset':
      final n = id == 'fontReset' ? 14 : (chat.font + (id == 'fontUp' ? 1 : -1)).clamp(12, 20).round();
      Bridge.send({'cmd': 'font', 'size': n});
    case 'git':
      chat.gitOpen = !chat.gitOpen;
      if (chat.gitOpen) gitDo('status');
      chat.notify();
    case 'reveal':
      if (chat.cwd.isNotEmpty) _call('openFolder', chat.cwd);
    case 'pin':
      if (chat.id != null) Bridge.send({'cmd': 'pin', 'id': chat.id, 'on': !_curPinned});
    case 'copyAll':
      if (chat.msgs.isNotEmpty) _copy(_markdown(chat.msgs), chat.start > 0 ? '已複製目前載入的對話' : '已複製整段對話');
    case 'regen':
      regenerate();
    case 'stop':
      Bridge.send({'cmd': 'stop'});
  }
}

/// 側欄：每個來源（本機 Claude Code、VPS…）一段，段裡先放釘選的，再依資料夾分小標題
void _pushSidebar() {
  final q = chat.search.trim().toLowerCase();
  final out = <Map<String, dynamic>>[];
  for (final src in chat.sources) {
    final all = (src['sessions'] as List).cast<Map>().where((s) => q.isEmpty || '${s['title']}'.toLowerCase().contains(q));
    Map<String, String> row(Map s) =>
        {'key': '${s['id']}', 'title': '${s['title']}', 'date': _when(s['time'] as int? ?? 0), 'pinned': s['pinned'] == true ? '1' : ''};
    final rows = <Map<String, String>>[];
    if (src['error'] != null) rows.add({'group': '${src['error']}'});
    // 釘選的放最上面，依專案位置分組：「已釘選 · A」「已釘選 · B」，照名稱排
    String folder(String cwd) => cwd == chat.home ? tr('家目錄') : _base(cwd);
    final pinGroups = <String, List<Map>>{};
    for (final s in all.where((s) => s['pinned'] == true)) {
      pinGroups.putIfAbsent(folder('${s['cwd']}'), () => []).add(s);
    }
    for (final k in pinGroups.keys.toList()..sort()) {
      rows.add({'group': tr('已釘選 · $k')});
      rows.addAll(pinGroups[k]!.map(row));
    }
    final groups = <String, List<Map>>{};
    for (final s in all.where((s) => s['pinned'] != true)) {
      groups.putIfAbsent('${s['cwd']}', () => []).add(s);
    }
    for (final e in groups.entries) {
      rows.add({'group': folder(e.key)});
      rows.addAll(e.value.map(row));
    }
    out.add({
      'id': src['id'],
      'name': tr('${src['name']}'),
      'symbol': src['symbol'],
      'image': src['image'],
      'collapsed': src['collapsed'] == true,
      'removable': src['removable'] == true,
      'remote': '${src['id']}'.startsWith('ssh-'),
      'rows': rows,
    });
  }
  _call('sessions', {'sources': out, 'sel': chat.id});
}

void _pushTitle() => _call('title', {'text': chat.opened ? (chat.title.isEmpty ? tr('新對話') : chat.title) : '', 'editable': chat.id != null});

Msg _msg(Map m) => Msg('${m['role']}', [for (final x in m['parts'] as List) Part.from(x as Map)]);

/// 整段對話轉成 Markdown（複製用）
String _markdown(Iterable<Msg> msgs) => msgs
    .map((m) => '${m.role == 'user' ? '**你**' : m.role == 'note' ? '**（摘要）**' : '**AI**'}\n\n${m.parts.where((x) => x.type == 'text').map((x) => x.text).join('\n\n')}')
    .join('\n\n---\n\n');

void _copy(String s, [String note = '已複製']) {
  Clipboard.setData(ClipboardData(text: s));
  chat.toast.value = note;
}

/// 開發用：KINTOUN_TRACE=檔案 時把步驟記下來（Windows 上看不到輸出時用）
void trace(String m) {
  final f = Platform.environment['KINTOUN_TRACE'];
  if (f == null) return;
  try {
    File(f).writeAsStringSync('${DateTime.now().toIso8601String()} $m\n', mode: FileMode.append);
  } catch (_) {}
}

void startChat() {
  nativeMenuChannel = Platform.isMacOS ? _native : null; // macOS 的下拉選單交給系統
  // 開發用截圖：視窗被蓋住時系統會暫停重畫，強迫它畫
  if (Platform.environment['GOKU_WINSHOT'] != null) {
    Timer.periodic(const Duration(milliseconds: 500), (_) => SchedulerBinding.instance.scheduleForcedFrame());
  }
  _native.setMethodCallHandler((c) async {
    final a = c.arguments;
    switch (c.method) {
      case 'blur':
        quickBlur?.call();
      case 'outside':
        quickOutside?.call();
      case 'spoken':
        chat.speaking = null;
        chat.notify();
      case 'git':
        chat.gitOpen = !chat.gitOpen;
        if (chat.gitOpen) gitDo('status');
        chat.notify();
      case 'reveal':
        if (chat.cwd.isNotEmpty) _call('openFolder', chat.cwd);
      case 'select':
        if (a != chat.id) Bridge.send({'cmd': 'open', 'id': a});
      case 'new':
        chat.picking = true;
        chat.wantFocus.value++;
        Bridge.send({'cmd': 'new', 'source': a});
      case 'refresh':
        Bridge.send({'cmd': 'refresh'});
      case 'addSource':
        Bridge.send({'cmd': 'addSource', ...Map<String, dynamic>.from(a as Map)});
      case 'removeSource':
        Bridge.send({'cmd': 'removeSource', 'source': a});
      case 'icon':
        Bridge.send({'cmd': 'icon', 'source': a['source'], 'path': a['path']});
      case 'rename':
        Bridge.send({'cmd': 'rename', 'source': a['source'], 'name': a['name']});
      case 'collapse':
        Bridge.send({'cmd': 'collapse', 'source': a['source'], 'collapsed': a['collapsed']});
      case 'search':
        chat.search = '$a';
        _pushSidebar();
      case 'pin':
        Bridge.send({'cmd': 'pin', 'id': a['id'], 'on': a['on']});
      case 'retitleSession':
        Bridge.send({'cmd': 'retitle', 'id': a['id'], 'title': a['title']});
        if (a['id'] == chat.id) chat.title = '${a['title']}';
        _pushTitle();
      case 'retitle':
        if (chat.id != null) Bridge.send({'cmd': 'retitle', 'id': chat.id, 'title': a});
        chat.title = '$a';
      case 'delete':
        Bridge.send({'cmd': 'delete', 'id': a});
      case 'deleteCur':
        if (chat.id != null) Bridge.send({'cmd': 'delete', 'id': chat.id});
      case 'regen':
        regenerate();
      case 'settings':
        Bridge.send({'cmd': 'settings'});
      case 'dictation':
        final m = a as Map;
        if (m['error'] != null) {
          chat.listening = false;
          chat.toast.value = '${m['error']}';
        } else if (m['on'] != null) {
          chat.listening = m['on'] == true;
        } else if (m['text'] != null) {
          chat.heard.value = '${m['text']}';
        }
        chat.notify();
      case 'window':
        Bridge.send({'cmd': 'window', 'id': a});
      case 'find':
        chat.find = '$a'.trim();
        if (chat.find.isEmpty) chat.found = [];
        Bridge.send({'cmd': 'find', 'q': chat.find});
        chat.notify();
      case 'copyAll':
        if (chat.msgs.isNotEmpty) _copy(_markdown(chat.msgs), chat.start > 0 ? '已複製目前載入的對話' : '已複製整段對話');
      case 'menu':
        _menuAction('$a');
    }
  });
  Bridge.on('init', (a) {
    chat.home = '${a['home'] ?? ''}';
    chat.claude = a['claude'] == true;
    chat.notify();
  });
  Bridge.on('sessions', (a) {
    chat.sources = List<Map>.from(a['sources'] as List);
    for (final src in chat.sources) {
      if (src['id'] == chat.source) chat.sourceName = tr('${src['name']}');
    }
    _pushSidebar();
  });
  Bridge.on('history', (a) {
    final switched = a['id'] != chat.id || !chat.opened;
    chat.opened = true;
    chat.busy = false;
    chat.loadingOlder = false;
    chat.id = a['id'] as String?;
    chat.start = a['start'] as int? ?? 0;
    final it = a['item'] as Map?;
    chat.title = it == null ? '' : '${it['title']}';
    final first = (a['messages'] as List).cast<Map>().where((m) => m['role'] == 'user').firstOrNull;
    if (chat.title.isEmpty && first != null) chat.title = '${(first['parts'] as List).first['text']}'.split('\n').first;
    chat.cwd = '${it?['cwd'] ?? a['cwd'] ?? ''}';
    if (a['source'] != null) chat.source = '${a['source']}';
    for (final src in chat.sources) {
      if (src['id'] == chat.source) chat.sourceName = tr('${src['name']}');
    }
    chat.msgs
      ..clear()
      ..addAll((a['messages'] as List).cast<Map>().map(_msg));
    final stat = (a['messages'] as List).cast<Map>().lastWhere((m) => m['stat'] != null, orElse: () => {})['stat'] as Map?;
    chat.used = stat?['used'] as int?;
    chat.turnMs = stat?['turnMs'] as int?;
    final sm = '${stat?['model'] ?? ''}';
    chat.realModel = sm;
    _stopTicker();
    _readBranch();
    if (chat.find.isNotEmpty) _call('clearFind');
    if (switched) chat.wantFocus.value++;
    chat.find = '';
    chat.found = [];
    if (chat.gitOpen) {
      chat.gitDiff = null;
      gitDo('status');
    }
    if (chat.id != null || chat.msgs.isNotEmpty) chat.picking = false;
    chat.notify();
    _pushSidebar();
    _pushTitle();
    // 開發用：KINTOUN_CHAT_GIT=1 打開 Git 面板
    if (Platform.environment['KINTOUN_CHAT_GIT'] != null && !chat.gitOpen) {
      chat.gitOpen = true;
      gitDo('status');
    }
  });
  Bridge.on('found', (a) {
    if ('${a['q']}' != chat.find) return;
    chat.found = (a['messages'] as List).cast<Map>().map(_msg).toList();
    chat.notify();
  });
  Bridge.on('older', (a) {
    if (a['id'] != chat.id) return;
    chat.loadingOlder = false;
    chat.start = a['start'] as int? ?? 0;
    chat.msgs.insertAll(0, (a['messages'] as List).cast<Map>().map(_msg));
    chat.notify();
  });
  Bridge.on('toast', (a) => chat.toast.value = '$a');
  Bridge.on('focus', (_) => _call('focus'));
  // 點人物打開：小視窗、收起側欄，出現在滑鼠旁邊
  Bridge.on('compact', (on) {
    if (!nativeUi) {
      chat.sideHidden = on != false;
      chat.notify();
    }
    // 小視窗的大小在設定裡（{w, h}）
    if (nativeUi || Platform.isWindows) _call('compact', on is Map ? on : (on == true ? {'w': 460, 'h': 620} : false));
  });
  Bridge.on('git', (a) {
    chat.gitBusy = false;
    final m = a as Map;
    if (m['error'] != null) {
      chat.toast.value = '${m['error']}';
      if (m['action'] == 'status') chat.git = {'error': m['error']};
    } else if (m['diff'] != null) {
      chat.gitDiff = '${m['diff']}';
      chat.gitPath = '${m['path']}';
    } else if (m['branches'] != null) {
      _pickBranch((m['branches'] as List).cast<String>());
    } else {
      chat.git = m;
      if (m['action'] == 'commit') chat.toast.value = tr('已提交');
      if (m['action'] == 'push') chat.toast.value = tr('已推送');
      if (m['action'] == 'pull') chat.toast.value = tr('已拉取');
    }
    chat.notify();
  });
  // 設定視窗改的：深淺色、字大小、送出鍵、語音語言、快捷鍵
  Bridge.on('config', (a) {
    chat.theme = '${a['theme'] ?? 'system'}';
    chat.font = (a['font'] as num? ?? 14).toDouble();
    chat.sendKey = '${a['sendKey'] ?? 'enter'}';
    chat.speechLang = '${a['speechLang'] ?? ''}';
    chat.hotkey = '${a['hotkey'] ?? ''}';
    final l = '${a['lang'] ?? 'zh'}';
    if (l != i18n.lang) {
      i18n.lang = l;
      if (nativeUi) _call('lang', l); // 系統畫的側欄、工具列、選單也跟著換
    }
    if (nativeUi) chatMenu();
    if (nativeUi) _call('font', chat.font); // 系統的側欄和標題也跟著放大縮小
    chat.fontFamily = '${a['fontFamily'] ?? ''}';
    chat.codeFont = '${a['codeFont'] ?? ''}';
    chat.fontWeight = (a['fontWeight'] as num? ?? 400).toInt();
    chat.lineHeight = (a['lineHeight'] as num? ?? 100) / 100;
    chat.letterSpacing = (a['letterSpacing'] as num? ?? 0) / 10;
    chat.scheme = '${a['scheme'] ?? ''}';
    chat.boldWeight = (a['boldWeight'] as num? ?? 600).toInt();
    chat.ligatures = a['ligatures'] != false;
    chat.fallbackFont = '${a['fallbackFont'] ?? ''}';
    chat.codeScale = (a['codeScale'] as num? ?? 100) / 100;
    chat.width = (a['width'] as num? ?? 760).toDouble();
    chat.para = (a['para'] as num? ?? 100) / 100;
    chat.quickAutoClose = a['quickAutoClose'] != false;
    chat.quickAnim = a['quickAnim'] != false;
    chat.quickPlace = '${a['quickPlace'] ?? 'pet'}';
    // 系統的側欄和工具列也跟著換深淺（選了配色方案就照方案）
    final sc = schemes[chat.scheme];
    if (nativeUi) _call('appearance', sc == null ? chat.theme : (sc.dark ? 'dark' : 'light'));
    chat.bg = a['bg'] as String?;
    chat.bgOpacity = (a['bgOpacity'] as num? ?? 35) / 100;
    chat.bgFit = '${a['bgFit'] ?? 'cover'}';
    chat.bgZoom = (a['bgZoom'] as num? ?? 100) / 100;
    chat.bgX = (a['bgX'] as num? ?? 0) / 100;
    chat.bgY = (a['bgY'] as num? ?? 0) / 100;
    chat.bgBlur = (a['bgBlur'] as num? ?? 0).toDouble();
    final petWas = chat.pet;
    chat.pet = a['pet'] == true;
    chat.petCorner = '${a['petCorner'] ?? 'br'}';
    chat.petSize = (a['petSize'] as num? ?? 96).toDouble();
    if (chat.pet && !petWas) {
      chat.petPaths.clear(); // 重新要動畫（人物可能換過）
      chat.petAsked.clear();
    }
    chat.notify();
  });
  Bridge.on('petClip', (a) {
    chat.petPaths['${a['state']}'] = '${a['path']}';
    chat.notify();
  });
  Bridge.on('opts', (a) {
    chat.model = a['model'] as String?;
    chat.effort = a['effort'] as String?;
    chat.mode = a['mode'] as String?;
    if (a['commands'] is List && (a['commands'] as List).isNotEmpty) chat.commands = (a['commands'] as List).cast<String>();
    chat.notify();
  });
  Bridge.on('ev', (e) => _onEv(e as Map));
  Bridge.start();
  Bridge.send({'cmd': 'ready'});
  // Windows 的視窗由 runner 建立；聊天視窗要大一點（快速提問自己決定大小）
  if (Platform.isWindows && Platform.environment['KINTOUN_UI'] != 'quick') _winChatSetup();
}

/// Windows 的聊天視窗：叫 runner 顯示；goku/win 還沒準備好就等一下再試（不然視窗一直藏著）
Future<void> _winChatSetup([int tries = 0]) async {
  try {
    winFrameInit();
    await const MethodChannel('goku/win').invokeMethod('setup', {'title': '筋斗雲', 'w': 1120.0, 'h': 740.0, 'minW': 760.0, 'minH': 480.0, 'zoom': 1.0});
  } on MissingPluginException {
    if (tries < 50) {
      await Future.delayed(const Duration(milliseconds: 100));
      return _winChatSetup(tries + 1);
    }
  }
}

void gitDo(String action, {String path = '', String arg = ''}) {
  chat.gitBusy = true;
  chat.notify();
  Bridge.send({'cmd': 'git', 'action': action, 'path': path, 'arg': arg});
}

Offset _branchAt = Offset.zero;
Future<void> _pickBranch(List<String> list) async {
  final items = [...list, '＋ 新分支…'];
  final cur = list.indexOf('${chat.git['branch']}');
  final i = await popMenu(items, _branchAt, checked: cur);
  if (i < 0) return;
  if (i == list.length) {
    final name = await _call('prompt', {'title': tr('新分支名稱'), 'value': ''});
    if (name is String && name.isNotEmpty) gitDo('newBranch', arg: name);
  } else if (i != cur) {
    gitDo('checkout', arg: list[i]);
  }
}

void loadOlder() {
  if (chat.start <= 0 || chat.loadingOlder) return;
  chat.loadingOlder = true;
  Bridge.send({'cmd': 'older', 'before': chat.start});
}

Msg _assistant() {
  if (chat.msgs.isEmpty || chat.msgs.last.role != 'assistant') chat.msgs.add(Msg('assistant', []));
  return chat.msgs.last;
}

void _onEv(Map e) {
  switch (e['kind']) {
    case 'session':
      final first = chat.id == null;
      chat.id = e['id'] as String?;
      if (first) {
        _pushTitle();
        _pushSidebar();
      }
    case 'text':
      final m = _assistant();
      if (m.parts.isEmpty || m.parts.last.type != 'text') m.parts.add(Part.text(''));
      m.parts.last.text += '${e['text']}';
    case 'tool':
      _assistant().parts.add(Part.tool('${e['id']}', '${e['name']}', e['input']));
    case 'toolResult':
      for (final m in chat.msgs.reversed) {
        for (final x in m.parts) {
          if (x.type == 'tool' && x.id == e['id']) {
            x.ok = e['ok'] == true;
            x.output = '${e['output'] ?? ''}';
          }
        }
      }
    case 'usage':
      chat.used = e['used'] as int?;
    case 'init':
      final c = (e['commands'] as List? ?? []).cast<String>();
      if (c.isNotEmpty) chat.commands = c;
      chat.realModel = '${e['model'] ?? ''}';
    case 'ask':
      _assistant().parts.add(Part.ask(e['id'] as int, '${e['tool']}', e['input']));
    case 'done':
      chat.busy = false;
      chat.doneAt = DateTime.now();
      _stopTicker();
      _expireAsks();
      if (e['error'] != null) _assistant().parts.add(Part.text('⚠️ ${e['error']}'));
    case 'exited':
      chat.busy = false;
      _stopTicker();
      _expireAsks();
  }
  chat.notify();
}

/// AI 停了，還沒回答的詢問就作廢
void _expireAsks() {
  for (final m in chat.msgs) {
    for (final x in m.parts) {
      if (x.type == 'ask' && x.answer == null) x.answer = 'expired';
    }
  }
}

/// 回覆裡的連結：只開 http／https（看不到真正的目標，file: 或程式路徑點了可能會執行東西）
void openLink(String url) {
  final u = Uri.tryParse(url.trim());
  if (u != null && (u.isScheme('http') || u.isScheme('https'))) {
    _call('open', u.toString());
  } else {
    chat.toast.value = tr('只能打開網址（http／https）');
  }
}

void answer(Part x, String choice) {
  x.answer = choice;
  Bridge.send({'cmd': 'answer', 'id': x.askId, 'choice': choice});
  chat.notify();
}

/// 朗讀：用系統的語音（再按一次停止）
void speak(Msg m, String text) {
  if (chat.speaking == m) {
    _call('speak', {'text': ''});
    chat.speaking = null;
  } else {
    final plain = text.replaceAll(RegExp(r'```[\s\S]*?```'), '').replaceAll(RegExp(r'[*`#>]'), '');
    _call('speak', {'text': plain});
    chat.speaking = m;
  }
  chat.notify();
}

void setOpts({String? model, String? effort, String? mode, bool clearModel = false}) {
  Bridge.send({
    'cmd': 'opts',
    'model': clearModel ? null : (model ?? chat.model),
    'effort': effort == '' ? null : (effort ?? chat.effort),
    'mode': mode == '' ? null : (mode ?? chat.mode),
  });
}

/// 系統原生的彈出選單；回傳選到第幾個（沒選 = -1）
Future<int> popMenu(List<String> items, Offset at, {int checked = -1}) async {
  final r = await _call('menu', {'items': items.map(tr).toList(), 'x': at.dx, 'y': at.dy, 'checked': checked});
  return r as int? ?? -1;
}

void send(String text) {
  final t = text.trim();
  if ((t.isEmpty && chat.files.isEmpty) || chat.busy) return;
  final files = List<String>.from(chat.files);
  chat.files.clear();
  if (chat.title.isEmpty) chat.title = t.split('\n').first;
  final wasOpen = chat.opened;
  chat.opened = true;
  chat.msgs.add(Msg('user', [Part.text(t)], files));
  chat.picking = false;
  chat.bigInput = false;
  chat.busy = true;
  _startTicker();
  chat.notify();
  if (!wasOpen) _pushTitle();
  Bridge.send({'cmd': 'send', 'text': t.isEmpty ? '請看附件' : t, 'files': files});
}

/// 這一輪的計時：送出時開始，每秒更新狀態列，結束時定格
void _startTicker() {
  chat.turnStart = DateTime.now();
  chat.turnMs = 0;
  chat.ticker?.cancel();
  chat.ticker = Timer.periodic(const Duration(seconds: 1), (_) {
    chat.turnMs = DateTime.now().difference(chat.turnStart!).inMilliseconds;
    chat.notify();
  });
}

void _stopTicker() {
  if (chat.ticker != null && chat.turnStart != null) {
    chat.turnMs = DateTime.now().difference(chat.turnStart!).inMilliseconds;
  }
  chat.ticker?.cancel();
  chat.ticker = null;
}

/// 本機資料夾才讀得到 Git 分支（SSH 的在遠端，先不顯示）
Future<void> _readBranch() async {
  chat.branch = '';
  final dir = chat.cwd;
  if (dir.isEmpty || !Directory(dir).existsSync()) return;
  try {
    final r = await Process.run('git', ['-C', dir, 'rev-parse', '--abbrev-ref', 'HEAD']);
    if (r.exitCode == 0 && chat.cwd == dir) {
      chat.branch = '${r.stdout}'.trim();
      chat.notify();
    }
  } catch (_) {}
}

String _dur(int? ms) {
  if (ms == null) return '—';
  final s = ms ~/ 1000, h = s ~/ 3600, m = (s % 3600) ~/ 60, ss = s % 60;
  if (h > 0) return '${h}h${'$m'.padLeft(2, '0')}m';
  if (m > 0) return '${m}m${'$ss'.padLeft(2, '0')}s';
  return '${ss}s';
}

/// claude-opus-5-5[1m] → Opus 5.5 (1M)
/// 各系列目前最新的版本；真的跑過的模型（realModel）會蓋過這裡
const _latest = {'opus': '5.5', 'sonnet': '5.5', 'haiku': '5.5', 'fable': '5.2'};
final _seen = <String, String>{};

/// 選單裡顯示的模型名字：Opus 5.5
String _modelName(String id) {
  final m = RegExp(r'claude-([a-z]+)-(\d+)-(\d+)').firstMatch(chat.realModel);
  if (m != null) _seen[m.group(1)!] = '${m.group(2)}.${m.group(3)}';
  final v = _seen[id] ?? _latest[id];
  final name = '${id[0].toUpperCase()}${id.substring(1)}';
  return v == null ? name : '$name $v';
}

String _pretty(String id) {
  final m = RegExp(r'claude-([a-z]+)-(\d+)-(\d+)').firstMatch(id);
  if (m == null) return id;
  final big = id.toLowerCase().contains('[1m]') ? ' (1M)' : '';
  return '${m.group(1)![0].toUpperCase()}${m.group(1)!.substring(1)} ${m.group(2)}.${m.group(3)}$big';
}

bool get _claudeSrc => chat.source == 'local-claude' || chat.source.startsWith('ssh-');

/// 狀態列的各段：上下文／分支／本輪／資料夾／模型
List<String> _statusSegs() {
  final model = chat.model ?? (chat.realModel.isNotEmpty ? chat.realModel : '');
  final segs = <String>[];
  if (_claudeSrc) {
    final limit = model.toLowerCase().contains('1m') ? 1000000 : 200000;
    if (chat.used != null) segs.add('${tr('對話記憶已用')} ${(chat.used! * 100 / limit).round().clamp(0, 100)}%');
  }
  final c = i18n.colon;
  if (chat.cwd.isNotEmpty) segs.add('${tr('專案位置')}$c${_base(chat.cwd)}');
  if (chat.branch.isNotEmpty) segs.add('${tr('Git 分支')}$c${chat.branch}');
  if (chat.turnMs != null) segs.add('${tr('本輪花費時間')}$c${_dur(chat.turnMs)}');
  if (model.isNotEmpty) segs.add('${tr('使用模型')}$c${_pretty(model)}');
  return segs;
}

/// 重新產生：把最後一句再問一次
void regenerate() {
  final last = chat.msgs.lastWhere((m) => m.role == 'user', orElse: () => Msg('', []));
  if (last.parts.isEmpty) return;
  send(last.parts.map((x) => x.text).join('\n'));
}

// ── 畫面 ──

// 開發用：KINTOUN_CHAT_SHOT=資料夾 時每 3 秒把聊天畫面（Flutter 畫的部分）存成 c00.png、c01.png…
final chatShotKey = GlobalKey();
/// 開發用：KINTOUN_TICK_LOG=檔案 時，打開 8 秒後量一次動畫計時有沒有在走（寫進檔案）
Future<void> tickTest() async {
  final log = Platform.environment['KINTOUN_TICK_LOG'];
  if (log == null) return;
  await Future.delayed(const Duration(seconds: 8));
  var last = Duration.zero, mark = Duration.zero;
  var n = 0;
  final sw = Stopwatch()..start();
  final tk = Ticker((d) {
    if (sw.elapsedMilliseconds < 1500) {
      mark = d; // 前 1.5 秒讓計時判斷完，只算最後 1 秒
      return;
    }
    last = d - mark;
    n++;
  })..start();
  await Future.delayed(const Duration(milliseconds: 2500));
  tk.dispose();
  File(log).writeAsStringSync('ui=${Platform.environment['KINTOUN_UI']} ticks=$n last=$last impeller=${Platform.environment['KINTOUN_GLASS']} stuck=${ClockBinding.stuck}\n', mode: FileMode.append);
}

/// 開發用：KINTOUN_PRESS_AT=x,y（畫面座標）時，打開 6 秒後在那裡模擬滑鼠按住 2 秒再放開，
/// 拿來截圖看按鈕按住時的玻璃效果（測試工具沒有點擊權限時用）
Future<void> pressTest() async {
  final at = Platform.environment['KINTOUN_PRESS_AT'];
  if (at == null) return;
  final v = at.split(',').map(double.parse).toList();
  final pos = Offset(v[0], v[1]), end = Offset(v[0] + (v.length > 2 ? v[2] : 0), v[1]);
  await Future.delayed(const Duration(seconds: 6));
  final b = GestureBinding.instance;
  final log = Platform.environment['KINTOUN_PRESS_LOG'];
  if (log != null) {
    final r = HitTestResult();
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    RendererBinding.instance.hitTestInView(r, pos, view.viewId);
    File(log).writeAsStringSync('size=${view.physicalSize / view.devicePixelRatio}\n${r.path.map((e) => e.target.runtimeType).join('\n')}');
  }
  b.handlePointerEvent(PointerAddedEvent(position: pos, kind: PointerDeviceKind.mouse));
  b.handlePointerEvent(PointerHoverEvent(position: pos, kind: PointerDeviceKind.mouse));
  await Future.delayed(const Duration(milliseconds: 300));
  b.handlePointerEvent(PointerDownEvent(position: pos, kind: PointerDeviceKind.mouse, buttons: kPrimaryButton, pointer: 7));
  if (log != null) {
    // 這個視窗的動畫計時有沒有在走
    var last = Duration.zero;
    final tk = Ticker((d) => last = d)..start();
    await Future.delayed(const Duration(milliseconds: 500));
    tk.dispose();
    File(log).writeAsStringSync('\nticker after 500ms: $last life=${SchedulerBinding.instance.lifecycleState} frames=${SchedulerBinding.instance.framesEnabled}', mode: FileMode.append);
  }
  // 慢慢往旁邊拖（看果凍拉伸）
  for (var i = 1; i <= 20; i++) {
    await Future.delayed(const Duration(milliseconds: 50));
    final p = Offset.lerp(pos, end, i / 20)!;
    b.handlePointerEvent(PointerMoveEvent(position: p, kind: PointerDeviceKind.mouse, buttons: kPrimaryButton, pointer: 7));
  }
  await Future.delayed(const Duration(milliseconds: 1000));
  b.handlePointerEvent(PointerUpEvent(position: end, kind: PointerDeviceKind.mouse, pointer: 7));
}

Future<void> chatShots({String env = 'KINTOUN_CHAT_SHOT', String prefix = 'c', GlobalKey? key}) async {
  final dir = Platform.environment[env];
  if (dir == null) return;
  for (var i = 0;; i++) {
    await Future.delayed(const Duration(seconds: 3));
    for (var k = 0; k < 10; k++) {
      SchedulerBinding.instance.scheduleForcedFrame();
      await Future.delayed(const Duration(milliseconds: 50));
    }
    final b = (key ?? chatShotKey).currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (b == null) continue;
    final img = await b.toImage(pixelRatio: 1);
    final d = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$prefix${i.toString().padLeft(3, '0')}.png').writeAsBytesSync(d!.buffer.asUint8List());
    File('$dir/$prefix${(i - 20).toString().padLeft(3, '0')}.png').delete().ignore(); // 只留最近 20 張
  }
}

class ChatApp extends StatelessWidget {
  const ChatApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: chat, builder: (context, _) => _app(context));
  }

  Widget _app(BuildContext context) {
    // 選了配色方案就照方案的深淺
    final dark = schemes[chat.scheme]?.dark ??
        switch (chat.theme) {
          'light' => false,
          'dark' => true,
          _ => MediaQuery.platformBrightnessOf(context) == Brightness.dark,
        };
    p = Pal(dark);
    return MaterialApp(
      // 設定裡的文字大小：14 是原本的大小
      builder: (context, child) => RepaintBoundary(
        key: chatShotKey,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(chat.font / 14)),
          child: Directionality(textDirection: i18n.rtl ? TextDirection.rtl : TextDirection.ltr, child: child!),
        ),
      ),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor: Colors.transparent,
        fontFamilyFallback: fonts,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        textSelectionTheme: TextSelectionThemeData(selectionColor: _C.blue.withValues(alpha: .3), cursorColor: _C.blue),
      ),
      navigatorKey: navKey,
      home: Scaffold(
        body: ListenableBuilder(
          listenable: chat,
          builder: (context, _) => nativeUi
              ? const ChatBackdrop(child: _Pane())
              : Row(children: [
                  if (!chat.sideHidden) SizedBox(width: 272, child: _Side()),
                  Expanded(child: Column(children: [_Bar(), const Expanded(child: ChatBackdrop(child: _Pane()))])),
                ]),
        ),
      ),
    );
  }
}

/// 顏色：照 macOS 26 的系統顏色
class _C {
  static bool get d => chat.previewDark ?? p.dark;
  /// 設定裡選的配色方案（沒選是 null，用系統的顏色）
  static Scheme? get sc => schemes[chat.scheme];
  static Color get bg => sc?.bg ?? (d ? const Color(0xff1e1e1e) : const Color(0xffffffff));
  static Color get bubble => sc?.bubble ?? (d ? const Color(0xff2f2f31) : const Color(0xffefeff1));
  static Color get line => sc?.line ?? (d ? const Color(0x24ffffff) : const Color(0x1a000000));
  static Color get ink => sc?.ink ?? (d ? const Color(0xffececee) : const Color(0xff1d1d1f));
  static Color get dim => sc?.dim ?? (d ? const Color(0x99ebebf5) : const Color(0x993c3c43));
  static Color get faint => sc?.faint ?? (d ? const Color(0x4debebf5) : const Color(0x4d3c3c43));
  static Color get blue => sc?.accent ?? (d ? const Color(0xff0a84ff) : const Color(0xff007aff));
  static Color get green => d ? const Color(0xff30d158) : const Color(0xff28a745);
  static Color get red => d ? const Color(0xffff453a) : const Color(0xffff3b30);
  static Color get code => sc?.code ?? (d ? const Color(0xff161618) : const Color(0xfff5f5f7));
  static Color get field => d ? const Color(0xff2a2a2c) : const Color(0xffffffff);
}

// 設定裡的字體、粗細、行高、字距（像 Tabby 那樣可以調）
FontWeight _fw(int v) => FontWeight.values[(v ~/ 100 - 1).clamp(0, 8)];
List<FontFeature>? get _liga => chat.ligatures ? null : const [FontFeature.disable('liga'), FontFeature.disable('calt')];
List<String> _fallback(List<String> base) => chat.fallbackFont.isEmpty ? base : [chat.fallbackFont, ...base];

TextStyle _s(double size, {Color? c, FontWeight w = FontWeight.w400, double h = 1.5}) => TextStyle(
      fontSize: size,
      color: c ?? _C.ink,
      // 一般字用「粗細」，粗體字用「粗體粗細」
      fontWeight: w == FontWeight.w400 ? _fw(chat.fontWeight) : (w.value >= 600 ? _fw(chat.boldWeight) : w),
      height: h >= 1.4 ? h * chat.lineHeight : h, // 內文才套行高，按鈕和小字不動
      letterSpacing: chat.letterSpacing,
      fontFamily: chat.fontFamily.isEmpty ? null : chat.fontFamily,
      fontFamilyFallback: _fallback(fonts),
      fontFeatures: _liga,
    );
TextStyle _m(double size, Color c) => TextStyle(
      fontSize: size * chat.codeScale,
      color: c,
      height: 1.5 * chat.lineHeight,
      letterSpacing: chat.letterSpacing,
      fontFamily: chat.codeFont.isEmpty ? (Platform.isWindows ? 'Consolas' : 'Menlo') : chat.codeFont,
      fontFamilyFallback: _fallback(mono),
      fontFeatures: _liga,
    );

Widget _w(Widget c) => Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: chat.width), child: SizedBox(width: double.infinity, child: c)));

class _Pane extends StatefulWidget {
  const _Pane();
  @override
  State<_Pane> createState() => _PaneState();
}

class _PaneState extends State<_Pane> with _Render<_Pane> {
  final scroll = ScrollController();
  final input = TextEditingController();
  final focus = FocusNode();
  bool far = false; // 離最下面很遠：顯示「到最下面」按鈕

  @override
  void initState() {
    super.initState();
    // 清單是倒過來的（0 = 最下面），捲到頂端附近就載入更早的訊息
    scroll.addListener(() {
      if (!scroll.hasClients) return;
      final p = scroll.position;
      if (p.pixels > p.maxScrollExtent - 600) loadOlder();
      final f = p.pixels > 400;
      if (f != far) setState(() => far = f);
    });
    chat.draft.addListener(_fill);
    chat.wantFocus.addListener(_focusInput);
    chat.heard.addListener(_heard);
    chat.toast.addListener(_toast);
  }

  /// 開始說話時輸入框原本的字；辨識結果接在後面
  String _spokenBase = '';

  void _heard() {
    final t = chat.heard.value;
    if (t == null) return;
    final sep = _spokenBase.isEmpty || _spokenBase.endsWith(' ') || _spokenBase.endsWith('\n') ? '' : ' ';
    input.text = '$_spokenBase$sep$t';
    input.selection = TextSelection.collapsed(offset: input.text.length);
  }

  void _focusInput() => WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());

  void _fill() {
    final d = chat.draft.value;
    if (d == null) return;
    input.text = d;
    input.selection = TextSelection.collapsed(offset: d.length);
    focus.requestFocus();
    chat.draft.value = null;
  }

  Timer? _toastTimer;
  void _toast() {
    _toastTimer?.cancel();
    if (chat.toast.value != null) _toastTimer = Timer(const Duration(milliseconds: 1600), () => chat.toast.value = null);
    setState(() {});
  }

  void _bottom() {
    if (!scroll.hasClients) return;
    if (scroll.offset > 2500) {
      scroll.jumpTo(0);
    } else {
      scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    setState(() => far = false);
  }

  // 自己聽 chat（外面包了 const 的 ChatBackdrop，不能靠外面重畫）
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: chat, builder: (context, _) => _drop());

  Widget _drop() => DropTarget(
        // 檔案拖進來就變成附件
        onDragDone: (d) {
          for (final f in d.files) {
            if (!chat.files.contains(f.path)) chat.files.add(f.path);
          }
          chat.notify();
        },
        child: _body(),
      );

  Widget _body() => Row(children: [
        Expanded(child: _main()),
        if (chat.gitOpen) SizedBox(width: 340, child: _GitPanel(copy: _copy, act: _act)),
      ]);

  bool? _chromePicking;

  Widget _main() {
    // 選 AI 的畫面不需要右上角的搜尋和選單
    final p = chat.picking && chat.msgs.isEmpty;
    if (nativeUi && p != _chromePicking) {
      _chromePicking = p;
      _call('chrome', p);
    }
    return _mainView();
  }

  Widget _mainView() => ColoredBox(
        color: Colors.transparent, // 底色和背景圖在 ChatBackdrop
        child: Column(children: [
          Expanded(
            child: Stack(children: [
              Positioned.fill(child: chat.picking && chat.msgs.isEmpty ? _picker() : (chat.opened ? _list() : _empty())),
              if (far && chat.opened)
                Positioned(
                  bottom: 10,
                  left: 0,
                  right: 0,
                  child: Center(child: _roundBtn(Icons.arrow_downward, tr('到最下面'), _bottom)),
                ),
              if (chat.toast.value != null)
                Positioned(
                  top: 8 + topPad,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Glass(
                      dark: _C.d,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                      child: Text(tr(chat.toast.value!), style: _s(12.5, h: 1.3, w: FontWeight.w500)),
                    ),
                  ),
                ),
            ]),
          ),
          // 一打開什麼都還沒選時不顯示輸入區；按 ＋ 或選一個對話才出現
          if (chat.opened || chat.picking) _input(),
        ]),
      );

  Widget _roundBtn(IconData ic, String tip, VoidCallback onTap) =>
      GlassIcon(dark: _C.d, icon: ic, tip: tip, size: 34, onTap: (_) => onTap());

  Widget _empty() => Center(
        child: Text(tr(chat.claude ? '選左邊的對話接著聊，或直接打字開始新的對話' : '找不到 Claude Code，請先安裝並登入'), style: _s(14, c: _C.dim)),
      );

  /// 開新對話：先選 AI（大圖卡片），再選專案位置，下面直接打字送出
  Widget _picker() {
    final cur = chat.sources.firstWhere((x) => x['id'] == chat.source, orElse: () => chat.sources.isEmpty ? {} : chat.sources.first);
    final isApi = '${cur['symbol']}' == 'globe';
    final remote = '${cur['id']}'.startsWith('ssh-');
    // 常用的專案位置：最近用過的優先，不夠再補舊對話用過的，最多 5 個
    // Windows 的路徑不分大小寫、斜線方向也可能不同（C:\tool 和 c:/tool 是同一個）
    String key(String d) => Platform.isWindows && !remote ? d.replaceAll('/', '\\').replaceAll(RegExp(r'\\+$'), '').toLowerCase() : d;
    final dirs = <String>[];
    void add(String d, {bool first = false}) {
      if (d.isEmpty || dirs.any((x) => key(x) == key(d))) return;
      first ? dirs.insert(0, d) : dirs.add(d);
    }
    for (final d in (cur['recent'] as List? ?? [])) {
      add('$d');
    }
    for (final x in (cur['sessions'] as List? ?? []).cast<Map>()) {
      add('${x['cwd'] ?? ''}');
    }
    add(chat.cwd, first: true);
    if (dirs.length > 5) dirs.removeRange(5, dirs.length);
    // 名字一樣的資料夾：多顯示上一層，看得出差別
    String label(String d) {
      final b = _base(d);
      if (dirs.where((x) => _base(x) == b).length < 2) return b;
      final parts = d.split(RegExp(r'[\\/]')).where((p) => p.isNotEmpty).toList();
      return parts.length >= 2 ? '${parts[parts.length - 2]}/$b' : d;
    }
    void pick(String id, String cwd) => Bridge.send({'cmd': 'new', 'source': id, 'cwd': cwd});
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(32, 40 + topPad, 32, 24),
      child: _w(Column(children: [
        Text(tr('要跟哪個 AI 聊？'), style: _s(22, w: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(tr('選好之後，在下面打字送出就會交給它處理'), style: _s(13, c: _C.dim)),
        const SizedBox(height: 28),
        Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
          for (final x in chat.sources)
            GlassTap(
              dark: _C.d,
              radius: 20,
              width: 150,
              height: 132,
              tint: x['id'] == chat.source ? _C.blue.withValues(alpha: .22) : null,
              onTap: (_) => pick('${x['id']}', ''),
              child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: x['id'] == chat.source ? _C.blue : Colors.transparent, width: 2),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    _bigLogo(x),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(tr('${x['name']}'), style: _s(13, w: FontWeight.w600), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  ]),
              ),
            ),
        ]),
        if (!isApi) ...[
          const SizedBox(height: 30),
          Text(tr('專案位置'), style: _s(13, c: _C.dim, w: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            for (final d in dirs)
              _chipBtn(label(d), key(d) == key(chat.cwd), () => pick(chat.source, d), tip: d),
            _chipBtn(remote ? '輸入路徑…' : '選擇其他資料夾…', false, () async {
              final r = remote
                  ? await _call('prompt', {'title': tr('遠端的專案路徑'), 'value': chat.cwd})
                  : await _call('pickFolder');
              if (r is String && r.isNotEmpty) pick(chat.source, r);
            }),
          ]),
          if (chat.cwd.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(chat.cwd, style: _s(11, c: _C.faint)),
          ],
        ],
      ])),
    );
  }

  Widget _bigLogo(Map x) {
    final sym = '${x['symbol']}';
    final img = x['image'];
    if (img is String && File(img).existsSync()) {
      return ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(File(img), width: 48, height: 48, fit: BoxFit.cover));
    }
    if (sym.startsWith('logo:')) {
      final n = sym.substring(5);
      return Image.asset('assets/ai/$n.png', width: 48, height: 48, color: n == 'copilot' ? _C.ink : null);
    }
    return Icon(sym == 'globe' ? Icons.public : Icons.memory, size: 44, color: _C.dim);
  }

  Widget _chipBtn(String text, bool on, VoidCallback onTap, {String? tip}) => GlassTap(
        dark: _C.d,
        tip: tip,
        tint: on ? _C.blue.withValues(alpha: .92) : null,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
        onTap: (_) => onTap(),
        child: Text(tr(text), style: _s(13, c: on ? Colors.white : _C.ink)),
      );

  /// 對話中搜尋的結果：每則顯示關鍵字前後一段，關鍵字標黃
  Widget _foundList() => ListView(
        padding: EdgeInsets.fromLTRB(32, 16 + topPad, 32, 12),
        children: [
          _w(Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(tr(chat.found.isEmpty ? '找不到「${chat.find}」' : '找到 ${chat.found.length} 則包含「${chat.find}」的訊息'),
                style: _s(12, c: _C.dim)),
          )),
          for (final m in chat.found)
            _w(Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: _C.bubble, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.role == 'user' ? tr('你') : 'AI', style: _s(11, c: _C.dim, w: FontWeight.w600)),
                const SizedBox(height: 4),
                SelectableText.rich(_hit(_text(m), chat.find), style: _s(13, h: 1.5)),
              ]),
            )),
        ],
      );

  TextSpan _hit(String text, String q) {
    final low = text.toLowerCase(), lq = q.toLowerCase();
    var i = low.indexOf(lq);
    if (i < 0) return TextSpan(text: text.length > 200 ? '${text.substring(0, 200)}…' : text);
    final from = (i - 80).clamp(0, text.length);
    final to = (i + q.length + 160).clamp(0, text.length);
    final part = text.substring(from, to), pl = part.toLowerCase();
    final spans = <TextSpan>[if (from > 0) const TextSpan(text: '…')];
    var p = 0;
    while ((i = pl.indexOf(lq, p)) >= 0) {
      spans.add(TextSpan(text: part.substring(p, i)));
      spans.add(TextSpan(text: part.substring(i, i + q.length), style: const TextStyle(backgroundColor: Color(0x66ffd60a), fontWeight: FontWeight.w600)));
      p = i + q.length;
    }
    spans.add(TextSpan(text: part.substring(p)));
    if (to < text.length) spans.add(const TextSpan(text: '…'));
    return TextSpan(children: spans);
  }

  /// 倒過來的清單：一打開就在最下面，往上捲才建立舊訊息的畫面
  Widget _list() {
    if (chat.find.isNotEmpty) return _foundList();
    final n = chat.msgs.length;
    final extra = chat.busy ? 1 : 0;
    return SelectionArea(
      child: ListView.builder(
        controller: scroll,
        reverse: true,
        padding: EdgeInsets.fromLTRB(32, 16, 32, 12 + topPad),
        itemCount: n + extra + 1,
        itemBuilder: (context, i) {
          if (i < extra) {
            return _w(Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Row(children: [_Dots(color: _C.ink)]),
            ));
          }
          final k = n - 1 - (i - extra);
          if (k < 0) {
            // 最上面：還有更早的就顯示載入中，全部載完就顯示資料夾
            return _w(Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: chat.start > 0
                  ? Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 1.6, color: _C.dim)))
                  : Text(chat.cwd.isEmpty ? chat.sourceName : '${chat.sourceName} · ${_base(chat.cwd)}',
                      style: _s(12, c: _C.dim), textAlign: TextAlign.center),
            ));
          }
          final m = chat.msgs[k];
          final last = k == n - 1;
          return _w(Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: m.role == 'user' ? _user(m) : m.role == 'note' ? _SummaryNote(_text(m)) : _assistantView(m, last: last && !chat.busy),
          ));
        },
      ),
    );
  }

  Widget _pillBtn(IconData ic, String tip, VoidCallback onTap) => Tooltip(
        message: tr(tip),
        child: GestureDetector(
          onTap: onTap,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6), child: Icon(ic, size: 17, color: _C.ink)),
          ),
        ),
      );

  String _text(Msg m) => m.parts.where((x) => x.type == 'text').map((x) => x.text).join('\n\n');

  Widget _user(Msg m) => _Hover(
        builder: (hover) => Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final f in m.files) Padding(padding: const EdgeInsets.only(bottom: 8), child: _fileCard(f)),
          if (_text(m).trim().isNotEmpty) Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(color: _C.bubble, borderRadius: BorderRadius.circular(18)),
                child: Text(_text(m), style: _s(14)),
              ),
            ),
          ),
          SizedBox(
            height: 38,
            // 沒顯示的時候就不畫（玻璃很吃效能）
            child: !hover ? null : Opacity(
              opacity: 1,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Glass(
                  dark: _C.d,
                  tint: _C.d ? const Color(0x24ffffff) : const Color(0xfff2f2f4),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _pillBtn(Icons.copy_outlined, '複製', () => _copy(_text(m))),
                    _pillBtn(Icons.edit_outlined, '編輯後重新送出', () => chat.draft.value = _text(m)),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      );

  Widget _assistantView(Msg m, {bool last = false}) => _Hover(
        builder: (hover) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final x in m.parts)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: switch (x.type) { 'tool' => _tool(x), 'ask' => _ask(x), _ => _md(x.text) },
            ),
          // 跟 Siri 一樣：灰色膠囊裡一排按鈕，最後一則一直顯示，其他滑過去才出現
          SizedBox(
            height: 38,
            child: !(hover || last) ? null : Opacity(
              opacity: 1,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Glass(
                  dark: _C.d,
                  tint: _C.d ? const Color(0x24ffffff) : const Color(0xfff2f2f4),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _pillBtn(Icons.copy_outlined, '複製', () => _copy(_text(m))),
                    _pillBtn(chat.speaking == m ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
                        chat.speaking == m ? '停止朗讀' : '朗讀', () => speak(m, _text(m))),
                    if (last) _pillBtn(Icons.refresh, '重新產生', regenerate),
                  ]),
                ),
                ),
              ),
            ),
          ),
        ]),
      );

  // ── 輸入區：＋附件、文字、麥克風、送出；下面一排模型／思考強度／權限模式 ──

  void _submit() {
    if (chat.busy) return;
    final t = input.text;
    if (t.trim().isEmpty && chat.files.isEmpty) return;
    input.clear();
    _bottom();
    send(t);
  }

  Future<void> _pick(Offset at) async {
    final i = await popMenu(['圖片', '檔案'], at);
    if (i < 0) return;
    final r = await _call('pickFiles', i == 0 ? 'images' : 'files');
    if (r is List) {
      chat.files.addAll(r.cast<String>().where((f) => !chat.files.contains(f)));
      chat.notify();
    }
  }

  static const _modelIds = ['opus', 'sonnet', 'haiku', 'fable'];

  /// 模型選單：名字後面帶版本（Opus 5.5）；預設的那一項也寫出實際是哪個模型
  List<(String, String?)> get _models => [
        (chat.realModel.isNotEmpty && chat.model == null ? '${tr('預設模型')}（${_pretty(chat.realModel)}）' : '預設模型', null),
        for (final id in _modelIds) (_modelName(id), id),
      ];
  static const _efforts = [('預設', null), ('低', 'low'), ('中', 'medium'), ('高', 'high'), ('很高', 'xhigh'), ('最高', 'max')];
  static const _modes = [
    ('照 Claude Code 設定', null),
    ('每次詢問', 'manual'),
    ('自動接受修改', 'acceptEdits'),
    ('規劃模式', 'plan'),
    ('自動判斷', 'auto'),
  ];

  bool get _isClaude => chat.source == 'local-claude' || chat.source.startsWith('ssh-');


  String _label(List<(String, String?)> list, String? v, String fallback) =>
      list.firstWhere((e) => e.$2 == v, orElse: () => (v ?? fallback, v)).$1;

  Widget _opt(String text, List<(String, String?)> list, String? cur, void Function(String?) pick) => Builder(
        builder: (ctx) => GestureDetector(
          onTapDown: (d) async {
            // 選單從文字的左下角打開（跟＋的選單一樣），不跟著滑鼠點的位置
            final box = ctx.findRenderObject() as RenderBox?;
            final at = box == null ? d.globalPosition : box.localToGlobal(Offset(0, box.size.height + 2));
            final i = await popMenu([for (final e in list) e.$1], at, checked: list.indexWhere((e) => e.$2 == cur));
            if (i >= 0) pick(list[i].$2);
          },
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(text, style: _s(12, c: _C.dim, h: 1.2)),
                Icon(Icons.expand_more, size: 13, color: _C.faint),
              ]),
            ),
          ),
        ),
      );

  /// 打 / 開頭時，列出符合的斜線指令
  /// 斜線指令提示：目前符合的清單（沒有提示時是空的）
  List<String> _slashList() {
    final t = input.text;
    if (!t.startsWith('/') || t.contains(' ') || t.contains('\n') || chat.commands.isEmpty) return const [];
    final q = t.substring(1).toLowerCase();
    final list = chat.commands.where((c) => c.toLowerCase().contains(q)).take(8).toList();
    if (list.length == 1 && list.first == t.substring(1)) return const [];
    return list;
  }

  /// 用鍵盤上下選到第幾個
  int _slashAt = 0;

  /// 輸入框上一次有沒有字（判斷「刪到空」用）
  bool _hadText = false;

  void _pickSlash(String c) {
    input.text = '/$c ';
    input.selection = TextSelection.collapsed(offset: input.text.length);
    focus.requestFocus();
  }

  Widget _slash() {
    final list = _slashList();
    if (list.isEmpty) return const SizedBox();
    if (_slashAt >= list.length) _slashAt = 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, left: 46, right: 46),
      child: Glass(
      dark: _C.d,
      radius: 14,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, c) in list.indexed)
          GestureDetector(
            onTap: () => _pickSlash(c),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => setState(() => _slashAt = i),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: i == _slashAt ? _C.blue : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text('/$c', style: _m(12.5, i == _slashAt ? Colors.white : _C.ink)),
              ),
            ),
          ),
      ]),
    ),
    );
  }

  Widget _input() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: _w(Column(children: [
          ListenableBuilder(listenable: input, builder: (context, _) => _slash()),
          if (chat.opened && !(chat.picking && chat.msgs.isEmpty))
            Padding(
              padding: const EdgeInsets.only(left: 52, right: 52, bottom: 6),
              child: Row(children: [
                Expanded(
                  child: Text(_statusSegs().join('   ·   '),
                      style: _s(12, c: _C.dim), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ]),
            ),
          // 跟 Siri 一樣：＋在框外左邊，麥克風／送出在框外右邊
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            GlassBtn(symbol: 'plus', icon: Icons.add, tip: tr('加入圖片或檔案'), onTap: _pick),
            const SizedBox(width: 8),
            Expanded(
              child: Glass(
                dark: _C.d,
                outline: _C.d ? const Color(0x40ffffff) : const Color(0x2e000000),
                radius: chat.files.isEmpty && !chat.bigInput ? 20 : 16,
                tint: _C.d ? const Color(0x24ffffff) : const Color(0xf5ffffff),
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (chat.files.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 6),
                      child: Wrap(spacing: 8, runSpacing: 8, children: [for (final f in chat.files) _thumb(f)]),
                    ),
                  Focus(
                    onKeyEvent: (n, e) {
                      // 有斜線指令提示時：上下選、Enter／Tab 選定、Esc 關掉
                      final sl = _slashList();
                      if (sl.isNotEmpty && (e is KeyDownEvent || e is KeyRepeatEvent) && !input.value.composing.isValid) {
                        final k = e.logicalKey;
                        if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.arrowUp) {
                          setState(() => _slashAt = (_slashAt + (k == LogicalKeyboardKey.arrowDown ? 1 : -1)) % sl.length);
                          return KeyEventResult.handled;
                        }
                        if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.tab) {
                          _pickSlash(sl[_slashAt.clamp(0, sl.length - 1)]);
                          _slashAt = 0;
                          return KeyEventResult.handled;
                        }
                        if (k == LogicalKeyboardKey.escape) {
                          input.text = '${input.text} ';
                          input.selection = TextSelection.collapsed(offset: input.text.length);
                          return KeyEventResult.handled;
                        }
                      }
                      // 送出鍵看設定：Enter 送出（Shift+Enter 換行），或 ⌘／Ctrl+Enter 送出（Enter 換行）；輸入法選字時不送
                      final kb = HardwareKeyboard.instance;
                      final mod = kb.isMetaPressed || kb.isControlPressed;
                      final want = chat.sendKey == 'mod_enter' ? mod : !kb.isShiftPressed;
                      if (e is KeyDownEvent &&
                          e.logicalKey == LogicalKeyboardKey.enter &&
                          want &&
                          !input.value.composing.isValid) {
                        _submit();
                        return KeyEventResult.handled;
                      }
                      return KeyEventResult.ignored;
                    },
                    child: _expandable(TextField(
                      controller: input,
                      focusNode: focus,
                      minLines: chat.bigInput ? null : 1,
                      maxLines: chat.bigInput ? null : 8,
                      expands: chat.bigInput,
                      // 一行的時候文字和提示字垂直置中；放大後從上面開始
                      textAlignVertical: chat.bigInput ? TextAlignVertical.top : TextAlignVertical.center,
                      style: _s(14, h: 1.4).copyWith(leadingDistribution: TextLeadingDistribution.even),
                      decoration: InputDecoration(
                        isCollapsed: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 7),
                        border: InputBorder.none,
                        hintText: tr('傳訊息給 ${chat.sourceName.split(' · ').last}…'),
                        hintStyle: _s(14, c: _C.faint, h: 1.4).copyWith(leadingDistribution: TextLeadingDistribution.even),
                      ),
                    )),
                  ),
                ]),
                ),
              ),
            ),
            const SizedBox(width: 8),
            // 有字或附件＝送出；AI 在回答＝停止；其他＝麥克風
            ListenableBuilder(
              listenable: input,
              builder: (context, _) {
                // 同一顆按鈕換圖示，系統的玻璃按鈕不用重建
                final (sym, ic, tip, blue) = chat.listening
                    ? ('stop.fill', Icons.stop_rounded, '停止語音輸入', true)
                    : chat.busy
                        ? ('stop.fill', Icons.stop_rounded, '停止', false)
                        : (input.text.trim().isNotEmpty || chat.files.isNotEmpty)
                            ? ('arrow.up', Icons.arrow_upward, '送出', true)
                            : ('mic', Icons.mic_none, '語音輸入', false);
                return GlassBtn(
                  symbol: sym,
                  icon: ic,
                  tip: tip,
                  blue: blue,
                  onTap: (_) {
                    if (chat.listening) {
                      _call('dictate'); // 再按一次停止
                    } else if (chat.busy) {
                      Bridge.send({'cmd': 'stop'});
                    } else if (input.text.trim().isNotEmpty || chat.files.isNotEmpty) {
                      _submit();
                    } else {
                      focus.requestFocus();
                      _spokenBase = input.text;
                      chat.heard.value = null;
                      _call('dictate', chat.speechLang);
                    }
                  },
                );
              },
            ),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            const SizedBox(width: 48),
            Expanded(child: Text(tr('AI 可能會出錯，重要的內容請自己再確認。'), style: _s(11, c: _C.faint), overflow: TextOverflow.ellipsis)),
            if (_isClaude) ...[
            _opt(chat.model == null ? (chat.realModel.isNotEmpty ? _pretty(chat.realModel) : tr('預設模型')) : _modelName(chat.model!), _models,
                chat.model, (v) => setOpts(model: v, clearModel: v == null)),
            _opt('${tr('思考')}${i18n.colon}${tr(_label(_efforts, chat.effort, '預設'))}', _efforts, chat.effort, (v) => setOpts(effort: v ?? '')),
            _opt(tr(_label(_modes, chat.mode, '照 Claude Code 設定')), _modes, chat.mode, (v) => setOpts(mode: v ?? '')),
            ],
            const SizedBox(width: 48),
          ]),
        ])),
      );

  /// 輸入框：右上角有放大／縮小鈕（打了 3 行以上或已放大時才出現）
  Widget _expandable(Widget field) => ListenableBuilder(
        listenable: input,
        builder: (context, _) {
          // 放大鈕一直都在；放大後把字全刪掉就自動縮回
          // 只有「本來有字、刪到空」才縮回；空的時候按放大要能放大
          final empty = input.text.isEmpty;
          if (chat.bigInput && empty && _hadText) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (chat.bigInput && input.text.isEmpty) {
                chat.bigInput = false;
                chat.notify();
              }
            });
          }
          _hadText = !empty;
          final h = MediaQuery.of(context).size.height;
          return Stack(children: [
            Padding(
              padding: const EdgeInsets.only(right: 30),
              child: chat.bigInput ? SizedBox(height: (h * .55).clamp(200, 700), child: field) : field,
            ),
            Positioned(
                top: 2,
                right: 0,
                child: _act(chat.bigInput ? Icons.close_fullscreen : Icons.open_in_full, chat.bigInput ? '縮小輸入框' : '放大輸入框', () {
                  chat.bigInput = !chat.bigInput;
                  chat.notify();
                  focus.requestFocus();
                }),
              ),
          ]);
        },
      );

  /// 輸入框裡的附件縮圖（滑過去出現 ✕）
  Widget _thumb(String f) => _Hover(
        builder: (hover) => Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 84,
            height: 84,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: _C.bubble,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _C.line),
            ),
            child: _isImage(f)
                ? Image.file(File(f), fit: BoxFit.cover, cacheWidth: 200, errorBuilder: (_, _, _) => _fileIcon(f))
                : Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      _fileIcon(f),
                      const SizedBox(height: 4),
                      Text(_base(f), style: _s(10, c: _C.dim), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
                    ]),
                  ),
          ),
          if (hover)
            Positioned(
              top: -6,
              right: -6,
              child: GestureDetector(
                onTap: () {
                  chat.files.remove(f);
                  chat.notify();
                },
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(color: _C.ink, shape: BoxShape.circle),
                  child: Icon(Icons.close, size: 13, color: _C.bg),
                ),
              ),
            ),
        ]),
      );

  Widget _fileIcon(String f) => Icon(Icons.description_outlined, size: 28, color: _C.dim);

  /// 送出後的附件卡片：圖片直接顯示，其他檔案是「圖示＋檔名＋類型·大小」
  Widget _fileCard(String f) {
    if (_isImage(f) && File(f).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260, maxHeight: 220),
          child: Image.file(File(f), fit: BoxFit.cover, cacheWidth: 600),
        ),
      );
    }
    return Container(
      width: 280,
      padding: const EdgeInsets.fromLTRB(14, 16, 18, 16),
      decoration: BoxDecoration(color: _C.bubble, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        _fileIcon(f),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_base(f).replaceFirst(RegExp(r'\.[^.]+$'), ''), style: _s(13, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(_fileInfo(f), style: _s(11, c: _C.dim)),
          ]),
        ),
      ]),
    );
  }

  @override
  void dispose() {
    chat.draft.removeListener(_fill);
    chat.wantFocus.removeListener(_focusInput);
    chat.toast.removeListener(_toast);
    _toastTimer?.cancel();
    scroll.dispose();
    input.dispose();
    focus.dispose();
    super.dispose();
  }
}


/// 滑鼠移上去才顯示的東西（複製、編輯按鈕）
class _Hover extends StatefulWidget {
  final Widget Function(bool hover) builder;
  const _Hover({required this.builder});
  @override
  State<_Hover> createState() => _HoverState();
}

class _HoverState extends State<_Hover> {
  bool h = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => h = true),
        onExit: (_) => setState(() => h = false),
        child: widget.builder(h),
      );
}

/// 右邊的 Git 面板
class _GitPanel extends StatefulWidget {
  final void Function(String, [String]) copy;
  final Widget Function(IconData, String, VoidCallback) act;
  const _GitPanel({required this.copy, required this.act});
  @override
  State<_GitPanel> createState() => _GitPanelState();
}

class _GitPanelState extends State<_GitPanel> {
  final msg = TextEditingController();

  @override
  void dispose() {
    msg.dispose();
    super.dispose();
  }

  Color _statusColor(String s) => switch (s) {
        'M' => _C.d ? const Color(0xffffd60a) : const Color(0xffb58900),
        'A' || '?' => _C.green,
        'D' => _C.red,
        _ => _C.dim,
      };

  @override
  Widget build(BuildContext context) {
    final g = chat.git;
    final files = (g['files'] as List? ?? []).cast<Map>();
    final staged = files.where((f) => f['x'] != ' ' && f['x'] != '?').length;
    return Container(
      decoration: BoxDecoration(color: _C.d ? const Color(0xff232325) : const Color(0xfffafafa), border: Border(left: BorderSide(color: _C.line))),
      padding: EdgeInsets.fromLTRB(14, 6 + topPad, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.account_tree_outlined, size: 16, color: _C.dim),
          const SizedBox(width: 6),
          Expanded(
            child: GestureDetector(
              onTapDown: (d) {
                _branchAt = d.globalPosition;
                gitDo('branches');
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: Row(children: [
                  Flexible(child: Text('${g['branch'] ?? ''}', style: _s(13, w: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                  Icon(Icons.expand_more, size: 14, color: _C.faint),
                  if ((g['ahead'] ?? 0) > 0) Text(' ↑${g['ahead']}', style: _s(12, c: _C.dim)),
                  if ((g['behind'] ?? 0) > 0) Text(' ↓${g['behind']}', style: _s(12, c: _C.dim)),
                ]),
              ),
            ),
          ),
          if (chat.gitBusy) SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.4, color: _C.dim)),
          widget.act(Icons.download_outlined, '拉取', () => gitDo('pull')),
          widget.act(Icons.upload_outlined, '推送', () => gitDo('push')),
          widget.act(Icons.refresh, '重新整理', () => gitDo('status')),
          widget.act(Icons.close, '關閉', () {
            chat.gitOpen = false;
            chat.notify();
          }),
        ]),
        if (g['error'] != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(tr('${g['error']}'), style: _s(12.5, c: _C.dim))),
        const SizedBox(height: 10),
        // 不是 Git 專案（或讀不到）時，不要再多一行「沒有變更」
        if (g['error'] == null) Row(children: [
          Text(tr(files.isEmpty ? '沒有變更' : '變更 ${files.length} 個檔案'), style: _s(12, c: _C.dim)),
          const Spacer(),
          if (files.isNotEmpty) GestureDetector(onTap: () => gitDo('stageAll'), child: Text(tr('全部勾選'), style: _s(12, c: _C.blue))),
        ]),
        const SizedBox(height: 4),
        Expanded(
          flex: 2,
          child: ListView(children: [
            for (final f in files)
              _row(f),
          ]),
        ),
        if (chat.gitDiff != null) ...[
          Row(children: [
            Expanded(child: Text(chat.gitPath ?? '', style: _s(11.5, c: _C.dim), overflow: TextOverflow.ellipsis)),
            widget.act(Icons.close, '關閉', () {
              chat.gitDiff = null;
              chat.notify();
            }),
          ]),
          Expanded(
            flex: 3,
            child: Container(
              decoration: BoxDecoration(color: _C.code, borderRadius: BorderRadius.circular(8), border: Border.all(color: _C.line)),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SelectableText.rich(TextSpan(children: [
                    for (final l in chat.gitDiff!.split('\n').take(3000))
                      TextSpan(
                        text: '$l\n',
                        style: _m(11.5, l.startsWith('+') && !l.startsWith('+++') ? _C.green : l.startsWith('-') && !l.startsWith('---') ? _C.red : l.startsWith('@@') ? _C.blue : _C.ink),
                      ),
                  ])),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: _C.field, borderRadius: BorderRadius.circular(10), border: Border.all(color: _C.line)),
          child: TextField(
            controller: msg,
            minLines: 2,
            maxLines: 5,
            style: _s(13, h: 1.4),
            decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: tr('提交說明'), hintStyle: _s(13, c: _C.faint, h: 1.4)),
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () {
            if (staged == 0) {
              chat.toast.value = tr('先勾選要提交的檔案');
              return;
            }
            if (msg.text.trim().isEmpty) {
              chat.toast.value = tr('請寫提交說明');
              return;
            }
            gitDo('commit', arg: msg.text.trim());
            msg.clear();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(color: staged > 0 ? _C.blue : _C.bubble, borderRadius: BorderRadius.circular(8)),
            child: Text(tr(staged > 0 ? '提交 $staged 個檔案' : '提交'), textAlign: TextAlign.center, style: _s(13, c: staged > 0 ? Colors.white : _C.dim, w: FontWeight.w500, h: 1.3)),
          ),
        ),
        if ((g['log'] as List? ?? []).isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(tr('最近的提交'), style: _s(11.5, c: _C.dim)),
          for (final l in (g['log'] as List).take(5)) Text('$l', style: _m(11, _C.dim), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ]),
    );
  }

  Widget _row(Map f) {
    final x = '${f['x']}', y = '${f['y']}', p = '${f['path']}';
    final staged = x != ' ' && x != '?';
    final st = x == '?' ? 'U' : (staged ? x : y);
    return GestureDetector(
      onTap: () => gitDo('diff', path: p),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          color: chat.gitPath == p && chat.gitDiff != null ? _C.bubble : null,
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            GestureDetector(
              onTap: () => gitDo(staged ? 'unstage' : 'stage', path: p),
              child: Icon(staged ? Icons.check_box : Icons.check_box_outline_blank, size: 16, color: staged ? _C.blue : _C.dim),
            ),
            const SizedBox(width: 6),
            Expanded(child: Text(p, style: _s(12.5, h: 1.3), overflow: TextOverflow.ellipsis)),
            Text(st, style: _m(11.5, _statusColor(st == 'U' ? '?' : st))),
          ]),
        ),
      ),
    );
  }
}

// ── Windows：Flutter 畫的側欄與工具列（macOS 用系統的）──

const _symbols = {
  'terminal': Icons.terminal,
  'atom': Icons.blur_on,
  'airplane': Icons.flight,
  'server.rack': Icons.dns_outlined,
  'globe': Icons.public,
  'cpu': Icons.memory,
};

Future<void> _addSource(Offset at) async {
  final i = await _flutterMenu(['新增 SSH 來源…', '新增 AI 網址…', '新增 ACP 指令…'], at, -1);
  List<String>? v;
  switch (i) {
    case 0:
      v = await _form('新增 SSH 來源', '連到 VPS 等主機，直接用那台已經裝好、登入好的 Claude Code。連線沿用你的 ~/.ssh/config（要能免密碼登入）。',
          [('名稱', '例如：家裡 VPS', false), ('主機', 'user@host 或 ~/.ssh/config 的別名', false), ('跳板（可空白）', '例如 user@jump-host', false)]);
      if (v != null) Bridge.send({'cmd': 'addSource', 'kind': 'ssh', 'name': v[0], 'host': v[1], 'jump': v[2]});
    case 1:
      v = await _form('新增 AI 網址', 'OpenAI 相容的網址（例如 Ollama、LM Studio）。金鑰存在系統的認證管理員。',
          [('名稱', '例如：家裡的 Ollama', false), ('網址', 'https://…/v1 或 http://localhost:11434/v1', false), ('模型', '例如 llama3.1', false), ('金鑰（可空白）', '', true)]);
      if (v != null) Bridge.send({'cmd': 'addSource', 'kind': 'api', 'name': v[0], 'url': v[1], 'model': v[2], 'key': v[3]});
    case 2:
      v = await _form('新增 ACP 指令', '其他支援 Agent Client Protocol 的 AI 指令。', [('名稱', '例如：Gemini CLI', false), ('指令', '例如 gemini --experimental-acp', false)]);
      if (v != null) Bridge.send({'cmd': 'addSource', 'kind': 'acp', 'name': v[0], 'command': v[1]});
  }
}

class _Side extends StatefulWidget {
  const _Side();
  @override
  State<_Side> createState() => _SideState();
}

class _SideState extends State<_Side> {
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Widget _icon(Map src) {
    final img = src['image'];
    if (img is String && File(img).existsSync()) {
      return ClipRRect(borderRadius: BorderRadius.circular(3), child: Image.file(File(img), width: 14, height: 14, fit: BoxFit.cover));
    }
    final sym = '${src['symbol']}';
    if (sym.startsWith('logo:')) {
      final name = sym.substring(5);
      // Copilot 的官方圖示是單色，跟著文字顏色
      return Image.asset('assets/ai/$name.png', width: 16, height: 16, color: name == 'copilot' ? _C.ink : null);
    }
    return Icon(_symbols[sym] ?? Icons.chat_bubble_outline, size: 16, color: _C.dim);
  }

  Future<void> _sourceMenu(Map src, Offset at) async {
    final id = '${src['id']}';
    final items = ['在這裡開新對話', if (src['remote'] == true) '重新整理', '-', '更換圖示…', '使用預設圖示', '重新命名…', if (src['removable'] == true) ...['-', '移除這個來源…']];
    final i = await _flutterMenu(items, at, -1);
    if (i < 0) return;
    switch (items[i]) {
      case '在這裡開新對話':
        chat.picking = true;
        Bridge.send({'cmd': 'new', 'source': id});
      case '重新整理':
        Bridge.send({'cmd': 'refresh'});
      case '更換圖示…':
        final f = await openFile(acceptedTypeGroups: [XTypeGroup(label: tr('圖片'), extensions: ['png', 'jpg', 'jpeg', 'gif', 'webp'])]);
        if (f != null) Bridge.send({'cmd': 'icon', 'source': id, 'path': f.path});
      case '使用預設圖示':
        Bridge.send({'cmd': 'icon', 'source': id, 'path': null});
      case '重新命名…':
        final n = await _promptDialog('重新命名', '${src['name']}');
        if (n != null && n.isNotEmpty) Bridge.send({'cmd': 'rename', 'source': id, 'name': n});
      case '移除這個來源…':
        if (await _confirm('移除「${src['name']}」？', '只會從側欄移除，不會刪除那邊的對話紀錄。', '移除')) Bridge.send({'cmd': 'removeSource', 'source': id});
    }
  }

  Future<void> _rowMenu(Map r, Offset at) async {
    final pinned = r['pinned'] == '1';
    final items = [pinned ? '取消釘選' : '釘選', '重新命名…', '在新視窗中打開', '-', '刪除…'];
    final i = await _flutterMenu(items, at, -1);
    final key = '${r['key']}';
    switch (i) {
      case 0:
        Bridge.send({'cmd': 'pin', 'id': key, 'on': !pinned});
      case 1:
        final t = await _promptDialog('重新命名對話', '${r['title']}');
        if (t != null && t.isNotEmpty) {
          Bridge.send({'cmd': 'retitle', 'id': key, 'title': t});
          if (key == chat.id) chat.title = t;
        }
      case 2:
        Bridge.send({'cmd': 'window', 'id': key});
      case 4:
        if (await _confirm('刪除「${r['title']}」？', '對話紀錄會移到資源回收筒，需要時可以救回來。', '刪除')) Bridge.send({'cmd': 'delete', 'id': key});
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (final src in chat.side) {
      final id = '${src['id']}';
      final shut = chat.collapsed.contains(id) || (src['collapsed'] == true && !chat.collapsed.contains('open:$id'));
      rows.add(GestureDetector(
        onTap: () {
          if (shut) {
            chat.collapsed.remove(id);
            chat.collapsed.add('open:$id');
          } else {
            chat.collapsed.add(id);
            chat.collapsed.remove('open:$id');
          }
          Bridge.send({'cmd': 'collapse', 'source': id, 'collapsed': !shut});
          chat.notify();
        },
        onSecondaryTapDown: (d) => _sourceMenu(src, d.globalPosition),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
            child: Row(children: [
              _icon(src),
              const SizedBox(width: 6),
              Expanded(child: Text(tr('${src['name']}'), style: _s(11.5, c: _C.dim, w: FontWeight.w600, h: 1.2), overflow: TextOverflow.ellipsis)),
              Icon(shut ? Icons.chevron_right : Icons.expand_more, size: 14, color: _C.faint),
            ]),
          ),
        ),
      ));
      if (shut) continue;
      final q = search.text.trim().toLowerCase();
      for (final r in (src['rows'] as List).cast<Map>()) {
        if (r['group'] != null) {
          rows.add(Padding(padding: const EdgeInsets.fromLTRB(12, 8, 10, 2), child: Text('${r['group']}', style: _s(11, c: _C.faint, w: FontWeight.w500, h: 1.2))));
          continue;
        }
        if (q.isNotEmpty && !'${r['title']}'.toLowerCase().contains(q)) continue;
        final sel = r['key'] == chat.id;
        rows.add(GestureDetector(
          onTap: () {
            if (r['key'] != chat.id) Bridge.send({'cmd': 'open', 'id': r['key']});
          },
          onSecondaryTapDown: (d) => _rowMenu(r, d.globalPosition),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              decoration: BoxDecoration(color: sel ? _C.blue : null, borderRadius: BorderRadius.circular(7)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${r['title']}', style: _s(13, c: sel ? Colors.white : _C.ink, h: 1.3), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${r['date']}', style: _s(11, c: sel ? Colors.white70 : _C.dim, h: 1.3)),
                  ]),
                ),
                if (r['pinned'] == '1') Icon(Icons.push_pin, size: 11, color: sel ? Colors.white70 : _C.faint),
              ]),
            ),
          ),
        ));
      }
    }
    return Container(
      decoration: BoxDecoration(color: _C.d ? const Color(0xff202022) : const Color(0xfff3f3f5), border: Border(right: BorderSide(color: _C.line))),
      child: Column(children: [
        SizedBox(
          height: 44,
          child: WinDrag(child: Row(children: [
            const SizedBox(width: 6),
            _barBtn(Icons.view_sidebar_outlined, '收合側欄', () {
              chat.sideHidden = true;
              chat.notify();
            }),
            const Spacer(),
            Builder(builder: (ctx) => _barBtn(Icons.create_new_folder_outlined, '新增來源', () {
                  final b = ctx.findRenderObject() as RenderBox;
                  _addSource(b.localToGlobal(Offset(0, b.size.height)));
                })),
            _barBtn(Icons.add, '新對話', () {
              chat.picking = true;
              Bridge.send({'cmd': 'new'});
            }),
            const SizedBox(width: 6),
          ])),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(color: _C.d ? const Color(0xff2c2c2e) : const Color(0xffe6e6e9), borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              Icon(Icons.search, size: 15, color: _C.dim),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  style: _s(13, h: 1.2),
                  decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: tr('搜尋對話'), hintStyle: _s(13, c: _C.faint, h: 1.2)),
                ),
              ),
            ]),
          ),
        ),
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 12), children: rows)),
      ]),
    );
  }
}

Widget _barBtn(IconData ic, String tip, VoidCallback onTap, {String? label}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: GlassTap(
        dark: _C.d,
        tip: tr(tip),
        height: 32,
        width: label == null ? 32 : null,
        padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 12),
        onTap: (_) => onTap(),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(ic, size: 17, color: _C.ink),
          if (label != null) ...[const SizedBox(width: 5), Text(tr(label), style: _s(12.5, h: 1.2))],
        ]),
      ),
    );

/// 右邊上方的工具列（Windows）：和 macOS 一樣——標題放正中間（點一下可以改）、右邊是「在這段對話中搜尋」和「⋯」選單
class _Bar extends StatefulWidget {
  const _Bar();
  @override
  State<_Bar> createState() => _BarState();
}

final _barFind = TextEditingController();
final _barFindFocus = FocusNode();

class _BarState extends State<_Bar> {
  bool editing = false;
  final c = TextEditingController();

  @override
  void initState() {
    super.initState();
    chat.addListener(_sync);
  }

  /// 換對話時搜尋被清掉：框裡的字也要清掉
  void _sync() {
    if (chat.find.isEmpty && _barFind.text.isNotEmpty && !_barFindFocus.hasFocus) _barFind.clear();
  }

  @override
  void dispose() {
    chat.removeListener(_sync);
    c.dispose();
    super.dispose();
  }

  void _done() {
    final t = c.text.trim();
    setState(() => editing = false);
    if (t.isEmpty || t == chat.title || chat.id == null) return;
    chat.title = t;
    Bridge.send({'cmd': 'retitle', 'id': chat.id, 'title': t});
    chat.notify();
  }

  void _find(String q) {
    chat.find = q.trim();
    if (chat.find.isEmpty) chat.found = [];
    Bridge.send({'cmd': 'find', 'q': chat.find});
    chat.notify();
  }

  Widget _search() => SizedBox(
        width: 200,
        height: 30,
        child: TextField(
          controller: _barFind,
          focusNode: _barFindFocus,
          onChanged: _find,
          style: _s(12.5, h: 1.2),
          cursorColor: const Color(0xff0a7aff),
          decoration: InputDecoration(
            isDense: true,
            hintText: tr('在這段對話中搜尋'),
            hintStyle: _s(12.5, c: _C.dim, h: 1.2),
            prefixIcon: Icon(Icons.search, size: 16, color: _C.dim),
            prefixIconConstraints: const BoxConstraints(minWidth: 30),
            suffixIcon: _barFind.text.isEmpty
                ? null
                : GestureDetector(
                    onTap: () {
                      _barFind.clear();
                      _find('');
                    },
                    child: Icon(Icons.cancel, size: 15, color: _C.dim),
                  ),
            suffixIconConstraints: const BoxConstraints(minWidth: 28),
            filled: true,
            fillColor: _C.d ? const Color(0x14ffffff) : const Color(0x0a000000),
            contentPadding: const EdgeInsets.symmetric(vertical: 7),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: _C.d ? const Color(0x33ffffff) : const Color(0x24000000))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xff0a7aff), width: 1.5)),
          ),
        ),
      );

  Future<void> _more(BuildContext ctx) async {
    final b = ctx.findRenderObject() as RenderBox;
    final at = b.localToGlobal(Offset(b.size.width - 220, b.size.height));
    final i = await _flutterMenu(['Git 面板', '開啟資料夾', '-', '複製整段對話', '-', '設定…', '-', '刪除這段對話…'], at, -1);
    switch (i) {
      case 0:
        chat.gitOpen = !chat.gitOpen;
        if (chat.gitOpen) gitDo('status');
        chat.notify();
      case 1:
        if (chat.cwd.isNotEmpty) _call('openFolder', chat.cwd);
      case 3:
        if (chat.msgs.isNotEmpty) _copy(_markdown(chat.msgs), chat.start > 0 ? '已複製目前載入的對話' : '已複製整段對話');
      case 5:
        Bridge.send({'cmd': 'settings'});
      case 7:
        if (chat.id != null && await _confirm('刪除這段對話？', '對話紀錄會移到資源回收筒。', '刪除')) Bridge.send({'cmd': 'delete', 'id': chat.id});
    }
  }

  Widget _titleBox(String title) => ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: editing
                ? TextField(
                    controller: c,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    onSubmitted: (_) => _done(),
                    onTapOutside: (_) => _done(),
                    style: _s(13, w: FontWeight.w600, h: 1.2),
                    decoration: const InputDecoration(isCollapsed: true, border: InputBorder.none),
                  )
                : MouseRegion(
                    cursor: chat.id == null ? MouseCursor.defer : SystemMouseCursors.text,
                    child: GestureDetector(
                      onTap: chat.id == null
                          ? null
                          : () => setState(() {
                                editing = true;
                                c.text = chat.title;
                              }),
                      child: Text(title, style: _s(13, w: FontWeight.w600, h: 1.2), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
          );

  @override
  Widget build(BuildContext context) {
    final title = chat.opened ? (chat.title.isEmpty ? tr('新對話') : chat.title) : '';
    // 新對話（還在選 AI）和剛打開的畫面不顯示搜尋和選單
    final tools = chat.opened && !(chat.picking && chat.msgs.isEmpty);
    return Container(
      height: 44,
      decoration: BoxDecoration(color: _C.bg, border: Border(bottom: BorderSide(color: _C.line))),
      // 標題放在左邊按鈕和右邊工具之間的空間正中間（不是整條的正中間），太長就變「…」，不會蓋到搜尋框
      child: WinDrag(child: Row(children: [
          const SizedBox(width: 6),
          if (chat.sideHidden)
            _barBtn(Icons.view_sidebar_outlined, '打開側欄', () {
              chat.sideHidden = false;
              chat.notify();
            }),
          Expanded(child: Center(child: _titleBox(title))),
          if (tools) ...[
            _search(),
            const SizedBox(width: 6),
            Builder(builder: (ctx) => _barBtn(Icons.more_horiz, '更多', () => _more(ctx))),
          ],
          // Windows：右上角是自己畫的最小化、最大化、關閉
          if (Platform.isWindows) ...[const SizedBox(width: 6), WinCaption(dark: _C.d, height: 43)] else const SizedBox(width: 8),
        ])),
    );
  }
}



/// 「之前的對話已整理成摘要」：一行小字，點了展開看摘要內容
class _SummaryNote extends StatefulWidget {
  final String text;
  const _SummaryNote(this.text);
  @override
  State<_SummaryNote> createState() => _SummaryNoteState();
}

class _SummaryNoteState extends State<_SummaryNote> {
  bool open = false;
  @override
  Widget build(BuildContext context) => Column(children: [
        GestureDetector(
          onTap: () => setState(() => open = !open),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Row(children: [
              Expanded(child: Divider(color: _C.line)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(open ? Icons.expand_less : Icons.expand_more, size: 15, color: _C.dim),
                  const SizedBox(width: 4),
                  Text(tr('之前的對話已整理成摘要'), style: _s(12, c: _C.dim)),
                ]),
              ),
              Expanded(child: Divider(color: _C.line)),
            ]),
          ),
        ),
        if (open)
          Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _C.bubble, borderRadius: BorderRadius.circular(12)),
            child: SelectableText(widget.text, style: _s(12.5, c: _C.dim, h: 1.5)),
          ),
      ]);
}

bool _isImage(String f) => RegExp(r'\.(png|jpe?g|gif|webp|heic|bmp|tiff?)$', caseSensitive: false).hasMatch(f);

/// 「PDF 文件 · 2.8 MB」
String _fileInfo(String f) {
  final ext = f.contains('.') ? f.split('.').last.toUpperCase() : '';
  final kind = tr(switch (ext) {
    'PDF' => 'PDF 文件',
    'TXT' || 'MD' => '文字檔',
    'ZIP' || 'RAR' || '7Z' => '壓縮檔',
    'DOC' || 'DOCX' => 'Word 文件',
    'XLS' || 'XLSX' || 'CSV' => '試算表',
    '' => '檔案',
    _ => '$ext 檔案',
  });
  try {
    final n = File(f).lengthSync();
    final size = n >= 1 << 20 ? '${(n / (1 << 20)).toStringAsFixed(1)} MB' : '${(n / 1024).ceil()} KB';
    return '$kind · $size';
  } catch (_) {
    return kind;
  }
}

/// 思考中的轉圈：一圈大小不一的點在轉（仿 Siri）
class _Dots extends StatefulWidget {
  final Color color;
  const _Dots({required this.color});
  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, _) => CustomPaint(size: const Size(22, 22), painter: _DotsPaint(c.value, widget.color)),
      );
}

class _DotsPaint extends CustomPainter {
  final double t;
  final Color color;
  _DotsPaint(this.t, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    const n = 8;
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    for (var i = 0; i < n; i++) {
      // 越前面的點越大、越深，整圈跟著轉
      final k = i / n;
      final a = (t + k) * 2 * math.pi;
      final p = Paint()..color = color.withValues(alpha: .25 + .75 * k);
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r, .9 + 1.6 * k, p);
    }
  }

  @override
  bool shouldRepaint(_DotsPaint o) => o.t != t || o.color != color;
}


/// 輸入框兩邊的 Liquid Glass 圓形按鈕（＋、麥克風、送出、停止）
class GlassBtn extends StatelessWidget {
  final String symbol, tip;
  final IconData icon;
  final bool blue;
  final void Function(Offset) onTap;
  const GlassBtn({super.key, required this.symbol, required this.icon, required this.tip, required this.onTap, this.blue = false});

  @override
  Widget build(BuildContext context) => GlassIcon(
        dark: _C.d,
        icon: icon,
        tip: tr(tip),
        tint: blue ? _C.blue.withValues(alpha: .95) : null,
        color: blue ? Colors.white : null,
        onTap: onTap,
      );
}


// ───────────────────────── 背景圖與角落的桌面寵物 ─────────────────────────

/// 對話區後面墊背景圖，角落放桌面寵物（點不到，不擋操作）
class ChatBackdrop extends StatelessWidget {
  final Widget child;
  const ChatBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: chat, builder: (context, _) => _stack());
  /// 角落人物要顯示嗎：只在打開的對話裡（新對話選 AI、剛打開的空白畫面不顯示）
  static bool get petShown => chat.pet && chat.opened && !(chat.picking && chat.msgs.isEmpty);

  Widget _stack() => LayoutBuilder(builder: (context, box) {
        // 人物不能擋到任何東西：對話欄最寬 760 置中，兩旁空白夠放就放旁邊；不夠就把對話區往另一邊擠，讓出位置
        final size = math.min(chat.petSize, math.min(box.maxWidth, box.maxHeight) * .25);
        final need = petShown ? size + 28 : 0.0;
        final margin = (box.maxWidth - 760) / 2;
        final pad = need > margin || chat.gitOpen ? need : 0.0; // Git 面板打開時旁邊不是空白，一定要讓出位置
        final right = chat.petCorner.endsWith('r');
        return Stack(fit: StackFit.expand, children: [
          ColoredBox(color: _C.bg),
          if (chat.bg != null && chat.bgOpacity > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: ChatBg(
                  path: chat.bg!,
                  opacity: chat.bgOpacity,
                  fit: chat.bgFit,
                  zoom: chat.bgZoom,
                  x: chat.bgX,
                  y: chat.bgY,
                  blur: chat.bgBlur,
                ),
              ),
            ),
          Padding(padding: EdgeInsets.only(left: right ? 0 : pad, right: right ? pad : 0), child: child),
          if (petShown) _CornerPet(size: size),
        ]);
      });
}

/// 背景圖：怎麼放、放大、位置、模糊、透明度（設定視窗的預覽也用這個）
class ChatBg extends StatelessWidget {
  final String path, fit;
  final double opacity, zoom, x, y, blur;
  const ChatBg({super.key, required this.path, required this.opacity, required this.fit, required this.zoom, required this.x, required this.y, required this.blur});

  @override
  Widget build(BuildContext context) {
    final file = File(path);
    if (!file.existsSync()) return const SizedBox();
    final align = Alignment(x, y);
    Widget img = switch (fit) {
      'tile' => Image.file(file, repeat: ImageRepeat.repeat, alignment: align, fit: BoxFit.none, scale: 1 / zoom),
      'center' => Image.file(file, fit: BoxFit.none, alignment: align, scale: 1 / zoom),
      'contain' => Image.file(file, fit: BoxFit.contain, alignment: align),
      'fill' => Image.file(file, fit: BoxFit.fill),
      _ => Image.file(file, fit: BoxFit.cover, alignment: align),
    };
    // 填滿／完整顯示再放大：以位置為中心放大，等於裁切
    if (zoom > 1 && (fit == 'cover' || fit == 'contain')) {
      img = Transform.scale(scale: zoom, alignment: align, child: img);
    }
    if (blur > 0) {
      img = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal), child: img);
    }
    return ClipRect(child: Opacity(opacity: opacity, child: SizedBox.expand(child: img)));
  }
}

class _CornerPet extends StatelessWidget {
  final double size;
  const _CornerPet({required this.size});

  String get _state {
    final asking = chat.msgs.isNotEmpty && chat.msgs.last.parts.any((p) => p.type == 'ask' && p.answer == null);
    if (asking) return 'waiting';
    if (chat.busy) return 'working';
    if (chat.doneAt != null && DateTime.now().difference(chat.doneAt!) < const Duration(seconds: 8)) return 'happy';
    return 'idle';
  }

  @override
  Widget build(BuildContext context) {
    final st = _state;
    // 做完的開心動畫：時間到換回平常
    if (st == 'happy') Future.delayed(const Duration(seconds: 8, milliseconds: 50), chat.notify);
    final path = chat.petPaths[st] ?? chat.petPaths['idle'];
    if (chat.petPaths[st] == null && chat.petAsked.add(st)) Bridge.send({'cmd': 'petClip', 'state': st});
    if (path == null) return const SizedBox();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final right = chat.petCorner.endsWith('r');
    final bottom = chat.petCorner.startsWith('b');
    return Positioned(
      right: right ? 14 : null,
      left: right ? null : 14,
      bottom: bottom ? 14 : null,
      top: bottom ? null : topPad + 10, // 上面的角落放在工具列下面
      width: size,
      height: size,
      child: IgnorePointer(
        child: Image.file(File(path), key: ValueKey(path), fit: BoxFit.contain, cacheWidth: (size * dpr).round(), gaplessPlayback: true),
      ),
    );
  }
}

/// 訊息的排版（Markdown、表格、程式碼）。聊天視窗和設定裡的預覽共用，預覽才會跟實際一樣
mixin _Render<T extends StatefulWidget> on State<T> {
  // ── 工具執行過程 ──

  static const _verbs = {
    'Bash': ('執行', Icons.terminal, 'command'),
    'Read': ('讀取', Icons.description_outlined, 'file_path'),
    'Write': ('寫入', Icons.note_add_outlined, 'file_path'),
    'Edit': ('修改', Icons.edit_note, 'file_path'),
    'MultiEdit': ('修改', Icons.edit_note, 'file_path'),
    'NotebookEdit': ('修改', Icons.edit_note, 'notebook_path'),
    'Grep': ('搜尋', Icons.search, 'pattern'),
    'Glob': ('找檔案', Icons.folder_open_outlined, 'pattern'),
    'WebFetch': ('讀網頁', Icons.public, 'url'),
    'WebSearch': ('搜尋網路', Icons.travel_explore, 'query'),
    'Task': ('交給助手', Icons.group_outlined, 'description'),
    'Agent': ('交給助手', Icons.group_outlined, 'description'),
    'TodoWrite': ('更新待辦', Icons.checklist, ''),
  };

  Widget _tool(Part x) {
    final v = _verbs[x.name];
    final inp = x.input is Map ? x.input as Map : const {};
    var target = v == null || v.$3.isEmpty ? '' : '${inp[v.$3] ?? ''}';
    if (v == null) target = inp.values.whereType<String>().firstOrNull ?? '';
    if (target == x.name) target = '';
    if (x.name == 'Read' || x.name == 'Write' || x.name.contains('Edit')) {
      if (chat.cwd.isNotEmpty && target.startsWith('${chat.cwd}/')) target = target.substring(chat.cwd.length + 1);
    }
    target = target.split('\n').first;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      GestureDetector(
        onTap: () => setState(() => x.open = !x.open),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Row(children: [
            Icon(v?.$2 ?? Icons.extension_outlined, size: 15, color: _C.dim),
            const SizedBox(width: 8),
            Text(tr(v?.$1 ?? x.name), style: _s(13, c: _C.dim)),
            const SizedBox(width: 6),
            Flexible(child: Text(target, style: _m(12.5, _C.ink), maxLines: 1, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 6),
            if (x.ok == true) Icon(Icons.check, size: 14, color: _C.green),
            if (x.ok == false) Icon(Icons.close, size: 14, color: _C.red),
            if (x.ok == null) SizedBox(width: 11, height: 11, child: CircularProgressIndicator(strokeWidth: 1.4, color: _C.dim)),
            const SizedBox(width: 4),
            Icon(x.open ? Icons.keyboard_arrow_down : Icons.chevron_right, size: 16, color: _C.faint),
          ]),
        ),
      ),
      if (x.open)
        Padding(
          padding: const EdgeInsets.fromLTRB(23, 6, 0, 4),
          child: _box([
            if (x.name == 'Bash') '\$ ${inp['command'] ?? ''}',
            if (x.name.contains('Edit') && inp['old_string'] != null) '− ${inp['old_string']}\n+ ${inp['new_string']}',
            if (x.output != null && x.output!.isNotEmpty) _clip(x.output!),
          ].join('\n\n')),
        ),
    ]);
  }

  String _clip(String s) => s.length > 6000 ? '${s.substring(0, 6000)}\n…（${tr('後面還有')} ${s.length - 6000}）' : s;

  // ── 權限詢問 ──

  Widget _ask(Part x) {
    final v = _verbs[x.name];
    final inp = x.input is Map ? x.input as Map : const {};
    final detail = switch (x.name) {
      'Bash' => '${inp['command'] ?? ''}',
      'Write' || 'Read' || 'Edit' || 'MultiEdit' => '${inp['file_path'] ?? ''}',
      'WebFetch' => '${inp['url'] ?? ''}',
      _ => inp.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
    };
    final verb = v?.$1 ?? x.name; // 翻譯時連動作一起換（AI 想要執行 → AI wants to run）
    final done = x.answer != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: _C.d ? const Color(0xff262628) : const Color(0xfff6f6f7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: done ? _C.line : _C.blue.withValues(alpha: .5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(v?.$2 ?? Icons.shield_outlined, size: 16, color: done ? _C.dim : _C.blue),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('AI 想要$verb'), style: _s(13, w: FontWeight.w600))),
          if (done)
            Text(tr(switch (x.answer) { 'deny' => '已拒絕', 'expired' => '已取消', 'always' => '這次對話都允許', _ => '已允許' }),
                style: _s(12, c: _C.dim)),
        ]),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: _C.code, borderRadius: BorderRadius.circular(8)),
            child: Text(detail.length > 2000 ? '${detail.substring(0, 2000)}…' : detail, style: _m(12.5, _C.ink)),
          ),
        ],
        if (!done) ...[
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            _pill('拒絕', () => answer(x, 'deny')),
            const SizedBox(width: 8),
            _pill('這次對話都允許', () => answer(x, 'always')),
            const SizedBox(width: 8),
            _pill('允許', () => answer(x, 'allow'), primary: true),
          ]),
        ],
      ]),
    );
  }

  Widget _pill(String s, VoidCallback onTap, {bool primary = false}) => GlassTap(
        dark: _C.d,
        tint: primary ? _C.blue.withValues(alpha: .92) : null,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
        onTap: (_) => onTap(),
        child: Text(tr(s), style: _s(13, c: primary ? Colors.white : _C.ink, w: FontWeight.w500, h: 1.3)),
      );

  Widget _act(IconData ic, String tip, VoidCallback onTap) => Tooltip(
        message: tr(tip),
        child: GestureDetector(
          onTap: onTap,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Padding(padding: const EdgeInsets.all(4), child: Icon(ic, size: 15, color: _C.dim)),
          ),
        ),
      );

  Widget _box(String s, {String? lang, bool copy = false}) => Container(
        width: double.infinity,
        decoration: BoxDecoration(color: _C.code, borderRadius: BorderRadius.circular(10), border: Border.all(color: _C.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (copy || (lang != null && lang.isNotEmpty))
            Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _C.line))),
              child: Row(children: [
                Text(lang ?? '', style: _s(11.5, c: _C.dim, h: 1.2)),
                const Spacer(),
                if (copy) _act(Icons.copy_outlined, '複製程式碼', () => _copy(s)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Text.rich(copy ? _hl(s, lang ?? '') : TextSpan(text: s), style: _m(12, _C.ink))),
          ),
        ]),
      );

  /// 簡單的程式碼上色：註解、字串、數字、常見關鍵字（不求完美，但比單色好讀）
  static const _kw = {
    'fn', 'let', 'mut', 'pub', 'use', 'mod', 'impl', 'struct', 'enum', 'match', 'if', 'else', 'for', 'while', 'loop', 'return', 'break',
    'continue', 'in', 'as', 'const', 'static', 'trait', 'where', 'self', 'Self', 'true', 'false', 'null', 'None', 'Some', 'Ok', 'Err',
    'class', 'def', 'import', 'from', 'with', 'try', 'except', 'finally', 'raise', 'lambda', 'yield', 'async', 'await', 'new', 'final',
    'var', 'function', 'export', 'default', 'extends', 'interface', 'type', 'void', 'int', 'double', 'bool', 'String', 'public', 'private',
    'protected', 'package', 'func', 'go', 'defer', 'case', 'switch', 'then', 'fi', 'do', 'done', 'echo', 'local', 'elif', 'and', 'or', 'not',
  };

  TextSpan _hl(String code, String lang) {
    final hash = {'sh', 'bash', 'zsh', 'shell', 'python', 'py', 'ruby', 'rb', 'yaml', 'yml', 'toml', 'dockerfile', 'make'}.contains(lang.toLowerCase());
    final kw = _C.sc?.kw ?? (_C.d ? const Color(0xffff7ab2) : const Color(0xffad3da4));
    final str = _C.sc?.str ?? (_C.d ? const Color(0xfffc6a5d) : const Color(0xffc41a16));
    final num = _C.sc?.num ?? (_C.d ? const Color(0xffd9c97c) : const Color(0xff1c00cf));
    final com = _C.sc?.com ?? (_C.d ? const Color(0xff7f8c98) : const Color(0xff5d6c79));
    final re = RegExp(hash
        ? r'''(#[^\n]*)|("(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')|(\b\d+(?:\.\d+)?\b)|(\b[A-Za-z_]\w*\b)'''
        : r'''(//[^\n]*|/\*[\s\S]*?\*/)|("(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'|`[^`]*`)|(\b\d+(?:\.\d+)?\b)|(\b[A-Za-z_]\w*\b)''');
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in re.allMatches(code)) {
      if (m.start > at) spans.add(TextSpan(text: code.substring(at, m.start)));
      final t = m.group(0)!;
      final c = m.group(1) != null
          ? com
          : m.group(2) != null
              ? str
              : m.group(3) != null
                  ? num
                  : (_kw.contains(t) ? kw : null);
      spans.add(TextSpan(text: t, style: c == null ? null : TextStyle(color: c)));
      at = m.end;
    }
    if (at < code.length) spans.add(TextSpan(text: code.substring(at)));
    return TextSpan(children: spans);
  }

  // ── Markdown（基本：標題、清單、粗體、行內程式碼、程式碼區塊）──

  Widget _md(String src) {
    final out = <Widget>[];
    final lines = src.split('\n');
    var i = 0;
    final para = <String>[];
    void flush() {
      if (para.isEmpty) return;
      out.add(Padding(padding: EdgeInsets.only(bottom: 6 * chat.para), child: Text.rich(_inline(para.join('\n'), _s(14, h: 1.65)))));
      para.clear();
    }

    while (i < lines.length) {
      final l = lines[i];
      final fence = RegExp(r'^\s*```(\S*)').firstMatch(l);
      if (fence != null) {
        flush();
        final code = <String>[];
        i++;
        while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
          code.add(lines[i++]);
        }
        i++;
        out.add(Padding(padding: EdgeInsets.only(bottom: 8 * chat.para), child: _box(code.join('\n'), lang: fence.group(1), copy: true)));
        continue;
      }
      // 表格：| a | b | 下一行是 |---|---|
      if (l.trimLeft().startsWith('|') && i + 1 < lines.length && RegExp(r'^\s*\|?\s*:?-{2,}').hasMatch(lines[i + 1])) {
        flush();
        List<String> cells(String r) {
          var t = r.trim();
          if (t.startsWith('|')) t = t.substring(1);
          if (t.endsWith('|')) t = t.substring(0, t.length - 1);
          return t.split('|').map((c) => c.trim()).toList();
        }
        final head = cells(l);
        final rows = <List<String>>[];
        i += 2;
        while (i < lines.length && lines[i].trimLeft().startsWith('|')) {
          rows.add(cells(lines[i++]));
        }
        out.add(Padding(padding: const EdgeInsets.only(top: 4, bottom: 10), child: _table(head, rows)));
        continue;
      }
      // 分隔線、引言
      if (RegExp(r'^\s*(-{3,}|\*{3,}|_{3,})\s*$').hasMatch(l)) {
        flush();
        out.add(Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Container(height: 1, color: _C.line)));
        i++;
        continue;
      }
      if (l.trimLeft().startsWith('>')) {
        flush();
        final q = <String>[];
        while (i < lines.length && lines[i].trimLeft().startsWith('>')) {
          q.add(lines[i++].trimLeft().substring(1).trimLeft());
        }
        out.add(Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(border: Border(left: BorderSide(color: _C.line, width: 3))),
          child: Text.rich(_inline(q.join('\n'), _s(14, c: _C.dim, h: 1.65))),
        ));
        continue;
      }
      final h = RegExp(r'^(#{1,4})\s+(.*)').firstMatch(l);
      final li = RegExp(r'^(\s*)([-*]|\d+\.)\s+(.*)').firstMatch(l);
      if (h != null) {
        flush();
        out.add(Padding(
          padding: EdgeInsets.only(top: 6 * chat.para, bottom: 4 * chat.para),
          child: Text.rich(_inline(h.group(2)!, _s(h.group(1)!.length <= 2 ? 16 : 14.5, w: FontWeight.w600))),
        ));
      } else if (li != null) {
        flush();
        final mark = li.group(2)!.endsWith('.') ? li.group(2)! : '•';
        out.add(Padding(
          padding: EdgeInsetsDirectional.only(start: 4.0 + li.group(1)!.length * 6, bottom: 3 * chat.para),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 18, child: Text(mark, style: _s(14, c: _C.dim, h: 1.65))),
            Expanded(child: Text.rich(_inline(li.group(3)!, _s(14, h: 1.65)))),
          ]),
        ));
      } else if (l.trim().isEmpty) {
        flush();
      } else {
        para.add(l);
      }
      i++;
    }
    flush();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: out);
  }

  /// 表格（仿 Siri）：表頭小字灰色，資料列一列有淡灰底、一列沒有
  Widget _table(List<String> head, List<List<String>> rows) {
    final n = head.length;
    Widget cell(String t, {bool header = false, bool first = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text.rich(_inline(t, header
              ? _s(11.5, c: _C.dim, w: FontWeight.w600)
              : _s(14, h: 1.45, w: first ? FontWeight.w600 : FontWeight.w400))),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 300, maxWidth: 900),
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
          defaultVerticalAlignment: TableCellVerticalAlignment.top,
          children: [
            TableRow(children: [for (var c = 0; c < n; c++) cell(head[c].toUpperCase(), header: true)]),
            for (var r = 0; r < rows.length; r++)
              TableRow(
                decoration: r.isEven ? BoxDecoration(color: _C.bubble.withValues(alpha: .6), borderRadius: BorderRadius.circular(8)) : null,
                children: [for (var c = 0; c < n; c++) cell(c < rows[r].length ? rows[r][c] : '', first: c == 0)],
              ),
          ],
        ),
      ),
    );
  }

  TextSpan _inline(String s, TextStyle base) {
    final spans = <InlineSpan>[];
    // 粗體、程式碼、連結、斜體（*字*）、刪除線（~~字~~）、直接寫出來的網址
    final re = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`|\[([^\]]+)\]\(([^)\s]+)\)|(?<![*\w])\*(?!\s)([^*\n]+?)(?<!\s)\*(?![*\w])|~~(.+?)~~|(https?://[^\s)）」』>\]。，、！？]+)');
    var at = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > at) spans.add(TextSpan(text: s.substring(at, m.start)));
      if (m.group(1) != null) {
        spans.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w600)));
      } else if (m.group(3) != null) {
        // 連結：只顯示文字，點了用系統開啟
        final url = m.group(4)!;
        spans.add(TextSpan(
          text: m.group(3),
          style: TextStyle(color: _C.blue),
          recognizer: TapGestureRecognizer()..onTap = () => openLink(url),
        ));
      } else if (m.group(5) != null) {
        spans.add(TextSpan(text: m.group(5), style: const TextStyle(fontStyle: FontStyle.italic)));
      } else if (m.group(6) != null) {
        spans.add(TextSpan(text: m.group(6), style: const TextStyle(decoration: TextDecoration.lineThrough)));
      } else if (m.group(7) != null) {
        final url = m.group(7)!;
        spans.add(TextSpan(
          text: url,
          style: TextStyle(color: _C.blue),
          recognizer: TapGestureRecognizer()..onTap = () => openLink(url),
        ));
      } else {
        spans.add(TextSpan(text: m.group(2), style: _m(base.fontSize! - 1.5, _C.ink).copyWith(backgroundColor: _C.bubble)));
      }
      at = m.end;
    }
    if (at < s.length) spans.add(TextSpan(text: s.substring(at)));
    return TextSpan(style: base, children: spans);
  }

}

/// 設定頁的文字預覽：用聊天視窗真正的排版畫一段範例
class ChatPreview extends StatefulWidget {
  final String user, reply;
  const ChatPreview({super.key, required this.user, required this.reply});
  @override
  State<ChatPreview> createState() => _ChatPreviewState();
}

class _ChatPreviewState extends State<ChatPreview> with _Render<ChatPreview> {
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
        decoration: BoxDecoration(color: _C.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: _C.line)),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(chat.font / 14)),
          child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: chat.width), child: _body())),
        ),
      );

  Widget _body() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Container(
            margin: const EdgeInsets.only(bottom: 14, left: 60),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: _C.bubble, borderRadius: BorderRadius.circular(18)),
            child: Text(widget.user, style: _s(14, h: 1.45)),
          ),
        ),
        _md(widget.reply),
      ]);
}

/// 設定視窗的預覽：把設定值抄進聊天的狀態，預覽才會用一樣的字和顏色
void syncChatLook(Map c, bool systemDark) {
  int n(String k, int d) => (c[k] as num? ?? d).toInt();
  chat.font = n('chat_font', 14).toDouble();
  chat.fontFamily = '${c['chat_font_family'] ?? ''}';
  chat.codeFont = '${c['chat_code_font'] ?? ''}';
  chat.fallbackFont = '${c['chat_fallback_font'] ?? ''}';
  chat.fontWeight = n('chat_font_weight', 400);
  chat.boldWeight = n('chat_bold_weight', 600);
  chat.lineHeight = n('chat_line_height', 100) / 100;
  chat.letterSpacing = n('chat_letter_spacing', 0) / 10;
  chat.ligatures = c['chat_ligatures'] != false;
  chat.codeScale = n('chat_code_scale', 100) / 100;
  chat.width = n('chat_width', 760).toDouble();
  chat.para = n('chat_para', 100) / 100;
  chat.scheme = '${c['chat_scheme'] ?? ''}';
  chat.previewDark = schemes[chat.scheme]?.dark ??
      switch ('${c['chat_theme'] ?? 'system'}') { 'dark' => true, 'light' => false, _ => systemDark };
}
