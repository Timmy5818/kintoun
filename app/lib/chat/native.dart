part of '../chat.dart';

// 呼叫視窗（macOS／Windows）的功能、對話框、選單列、側欄資料，以及啟動時接上管家和視窗的事件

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
        {'key': '${s['id']}', 'title': '${s['title']}', 'date': _when(s['time'] as int? ?? 0), 'pinned': s['pinned'] == true ? '1' : '', 'busy': chat.running.contains('${s['id']}') ? '1' : ''};
    final rows = <Map<String, String>>[];
    if (src['error'] != null) rows.add({'group': tr('${src['error']}')});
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
      'remote': src['id'] != 'local-claude' && !'${src['id']}'.startsWith('api-'), // 清單要另外問，選單才有「重新整理」
      'rows': rows,
    });
  }
  _call('sessions', {'sources': out, 'sel': chat.id});
}

void _pushTitle() => _call('title', {'text': chat.opened ? (chat.title.isEmpty ? tr('新對話') : chat.title) : '', 'editable': chat.id != null});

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
      // 打開中的這段在別的地方改了名
      for (final s in src['sessions'] as List) {
        if (s['id'] == chat.id && '${s['title']}'.isNotEmpty) chat.title = '${s['title']}';
      }
    }
    _pushTitle();
    _pushSidebar();
  });
  Bridge.on('running', (a) {
    chat.running = {...(a as List).cast<String>()};
    _pushSidebar();
  });
  Bridge.on('open', (a) {
    chat.elsewhere = {...(a as List).cast<String>()};
    chat.notify();
  });
  Bridge.on('clipFiles', (a) {
    final c = _clipWait;
    _clipWait = null;
    if (c != null && !c.isCompleted) c.complete(a is List ? a.map((x) => '$x').toList() : const <String>[]);
  });
  var opening = true;
  Bridge.on('history', (a) {
    // 電腦很慢時，開場的畫面還沒送來就已經先問了：問題要留著，不能被蓋掉
    final asked = opening && chat.busy ? chat.msgs.toList() : <Msg>[];
    opening = false;
    final switched = a['id'] != chat.id || !chat.opened;
    chat.opened = true;
    chat.busy = a['busy'] == true || asked.isNotEmpty;
    chat.loadingOlder = a['loading'] == true;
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
    final had = chat.msgs.length;
    chat.msgs
      ..clear()
      ..addAll((a['messages'] as List).cast<Map>().map(_msg))
      ..addAll(asked);
    if (chat.busy) quickHistory?.call(chat.msgs.length - had);
    final stat = (a['messages'] as List).cast<Map>().lastWhere((m) => m['stat'] != null, orElse: () => {})['stat'] as Map?;
    chat.used = stat?['used'] as int?;
    chat.turnMs = stat?['turnMs'] as int?;
    final sm = '${stat?['model'] ?? ''}';
    chat.realModel = sm;
    if (!chat.busy) _stopTicker();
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
      // 這些是翻好才存起來的，換語言要重翻，不然會留著舊語言
      for (final src in chat.sources) {
        if (src['id'] == chat.source) chat.sourceName = tr('${src['name']}');
      }
      _pushSidebar();
      _pushTitle();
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
    chat.windows = a['windows'] as Map? ?? {};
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
    await const MethodChannel('goku/win').invokeMethod('setup', {'title': 'Kumohane AI', 'w': 1120.0, 'h': 740.0, 'minW': 760.0, 'minH': 480.0, 'zoom': 1.0});
  } on MissingPluginException {
    if (tries < 50) {
      await Future.delayed(const Duration(milliseconds: 100));
      return _winChatSetup(tries + 1);
    }
  }
}
