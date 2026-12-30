part of '../chat.dart';

// 右邊的對話區：訊息清單、輸入框、附件、選 AI 的畫面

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
    devScreenshotSetup(scroll);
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
    if (chat.toast.value != null) _toastTimer = Timer(Duration(milliseconds: (1200 + tr(chat.toast.value!).length * 60).clamp(1600, 7000)), () => chat.toast.value = null);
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
    final p = !chat.opened || (chat.picking && chat.msgs.isEmpty); // 跟 Windows 的 _Bar 一樣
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

  /// 每個來源選過、但不在最近清單裡的位置：選了別的也要留著，不然按鈕會消失、其他的跟著移位，下一下就點錯
  final _pickedDirs = <String, List<String>>{};

  /// 開新對話：先選 AI（大圖卡片），再選專案位置，下面直接打字送出
  Widget _picker() {
    final cur = chat.sources.firstWhere((x) => x['id'] == chat.source, orElse: () => chat.sources.isEmpty ? {} : chat.sources.first);
    final isApi = '${cur['symbol']}' == 'globe';
    final remote = '${cur['id']}'.startsWith('ssh-');
    // 常用的專案位置：最近用過的優先，不夠再補舊對話用過的，最多 5 個
    // Windows 的路徑不分大小寫、斜線方向也可能不同（C:\tool 和 c:/tool 是同一個）
    String key(String d) => Platform.isWindows && !remote ? d.replaceAll('/', '\\').replaceAll(RegExp(r'\\+$'), '').toLowerCase() : d;
    final dirs = <String>[];
    void add(String d) {
      if (d.isEmpty || dirs.length >= 5 || dirs.any((x) => key(x) == key(d))) return;
      // 已經刪掉的資料夾不要列：管家不收，點了會跳回原本的位置，看起來像點不到
      if (!remote && !Directory(d).existsSync()) return;
      dirs.add(d);
    }
    final picked = _pickedDirs.putIfAbsent('${cur['id']}', () => []);
    void fill() {
      dirs.clear();
      picked.forEach(add);
      for (final d in (cur['recent'] as List? ?? [])) {
        add('$d');
      }
      for (final x in (cur['sessions'] as List? ?? []).cast<Map>()) {
        add('${x['cwd'] ?? ''}');
      }
    }

    fill();
    if (chat.cwd.isNotEmpty && !dirs.any((x) => key(x) == key(chat.cwd))) {
      picked.insert(0, chat.cwd); // 現在選的一定要看得到
      fill();
    }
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
              // 大小要寫死：玻璃按鈕會讓內容縮成文字的寬度，藍框就比卡片窄
              child: Container(
                  width: 150,
                  height: 132,
                  decoration: ShapeDecoration(
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: x['id'] == chat.source ? _C.blue : Colors.transparent, width: 2),
                    ),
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
    final extra = chat.working ? 1 : 0; // 正在跑：最下面顯示「思考中…」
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
              child: Row(children: [_Dots(color: _C.spin, label: true)]),
            ));
          }
          final k = n - 1 - (i - extra);
          if (k < 0) {
            // 最上面：還有更早的就顯示載入中，全部載完就顯示資料夾
            return _w(Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: chat.start > 0 || chat.loadingOlder
                  ? Center(child: _Dots(color: _C.spin, size: 18))
                  : Text(chat.cwd.isEmpty ? chat.sourceName : '${chat.sourceName} · ${_base(chat.cwd)}',
                      style: _s(12, c: _C.dim), textAlign: TextAlign.center),
            ));
          }
          final m = chat.msgs[k];
          final last = k == n - 1;
          return _w(Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: m.role == 'user' ? _user(m) : m.role == 'note' ? _SummaryNote(_text(m)) : _assistantView(m, last: last && !chat.working),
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
          for (final x in m.parts)
            if (x.type == 'image')
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280, maxHeight: 280),
                    child: Image.memory(x.bytes, gaplessPlayback: true, cacheWidth: 560, errorBuilder: (_, _, _) => const SizedBox()),
                  ),
                ),
              ),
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

  /// 這段對話也開在命令列：紅字提醒，點了說明原因
  Widget _alsoOpen() => MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => askChoice(
            context,
            dark: _C.d,
            title: tr('這段對話也開在命令列'),
            info: tr('命令列只在打開對話時讀一次內容，看不到這裡新增的訊息。兩邊都傳訊息的話，對話會分成兩條。\n\n請一次只用一邊：在這裡聊之前先關掉命令列的對話；要換回命令列時，再重新打開這段對話。'),
            buttons: [tr('知道了')],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline, size: 13, color: Color(0xffff453a)),
            const SizedBox(width: 4),
            Flexible(child: Text(tr('這段對話也開在命令列，兩邊不會同步'), style: _s(11, c: const Color(0xffff453a)), overflow: TextOverflow.ellipsis)),
          ]),
        ),
      );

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
                      // 貼上：圖片和檔案變成附件（輸入法選字時不接）
                      if (e is KeyDownEvent &&
                          e.logicalKey == LogicalKeyboardKey.keyV &&
                          (Platform.isMacOS ? HardwareKeyboard.instance.isMetaPressed : HardwareKeyboard.instance.isControlPressed) &&
                          !HardwareKeyboard.instance.isAltPressed &&
                          !input.value.composing.isValid) {
                        _paste(input, focus);
                        return KeyEventResult.handled;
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
            Expanded(
              child: chat.elsewhere.contains(chat.id)
                  ? _alsoOpen()
                  : Text(tr('AI 可能會出錯，重要的內容請自己再確認。'), style: _s(11, c: _C.faint), overflow: TextOverflow.ellipsis),
            ),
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
