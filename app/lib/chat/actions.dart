part of '../chat.dart';

// 聊天的動作：送出、收到管家的事件、權限回答、朗讀、Git、狀態列的文字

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
      chat.loadingOlder = false;
      chat.doneAt = DateTime.now();
      _stopTicker();
      _expireAsks();
      if (e['error'] != null) _assistant().parts.add(Part.text('⚠️ ${tr('${e['error']}')}'));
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

/// 正在等管家回答剪貼簿裡有什麼
Completer<List<String>>? _clipWait;

/// 貼上（快速提問和聊天視窗共用）：剪貼簿有圖片或檔案就當附件；沒有就照一般文字貼上（onlyFiles 時什麼都不做）
Future<void> _paste(TextEditingController input, FocusNode focus, {bool onlyFiles = false}) async {
  if (_clipWait != null) return; // 上一次還在等剪貼簿：不要重複問（回應會對錯）
  final c = Completer<List<String>>();
  _clipWait = c;
  Bridge.send({'cmd': 'clip'});
  final files = await c.future.timeout(const Duration(seconds: 3), onTimeout: () => const <String>[]);
  if (identical(_clipWait, c)) _clipWait = null;
  if (files.isNotEmpty) {
    chat.files.addAll(files.where((f) => !chat.files.contains(f)));
    chat.notify();
    focus.requestFocus();
    return;
  }
  if (onlyFiles) {
    chat.toast.value = tr('剪貼簿裡沒有圖片或檔案');
    return;
  }
  final t = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
  if (t == null || t.isEmpty) return;
  final sel = input.selection;
  final v = input.text;
  final a = sel.isValid ? sel.start : v.length, b = sel.isValid ? sel.end : v.length;
  input.value = TextEditingValue(text: v.replaceRange(a, b, t), selection: TextSelection.collapsed(offset: a + t.length));
}

/// 這個模型真正的上下文上限；還不知道（從來沒回答過）就是 null
int? contextLimit(Map windows, String model) {
  String base(String m) => m.split('[').first;
  return (windows[model] ?? windows.entries.where((e) => base('${e.key}') == base(model)).firstOrNull?.value) as int?;
}

bool get _claudeSrc => chat.source == 'local-claude' || chat.source.startsWith('ssh-');

/// 狀態列的各段：上下文／分支／本輪／資料夾／模型
List<String> _statusSegs() {
  final model = (_claudeSrc ? chat.model : null) ?? chat.realModel; // 選單選的模型只給 Claude Code 用
  final segs = <String>[];
  if (_claudeSrc) {
    final limit = contextLimit(chat.windows, chat.realModel);
    if (chat.used != null && limit != null) segs.add('${tr('對話記憶已用')} ${(chat.used! * 100 / limit).round().clamp(0, 100)}%');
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
