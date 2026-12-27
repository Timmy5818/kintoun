part of 'chat.dart';

// 快速提問：點桌面寵物跳出來的半透明小視窗（像 macOS 的 Siri）。
// 一開始只有輸入框和一張提示卡；送出後變成回答面板：左上關閉、右上放大（打開完整的聊天視窗到同一段對話）。
// 後面的模糊玻璃是系統畫的（macOS 的 NSVisualEffectView、Windows 的壓克力），形狀用 'shape' 告訴原生那邊。

bool get quickMode => Platform.environment['KINTOUN_UI'] == 'quick';

class QuickApp extends StatelessWidget {
  const QuickApp({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: chat,
        builder: (context, _) {
          // 跟 Siri 一樣一律用深色玻璃
          p = const Pal(true);
          chat.previewDark = true;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            navigatorKey: navKey,
            color: Colors.transparent,
            theme: ThemeData(
              brightness: Brightness.dark,
              scaffoldBackgroundColor: Colors.transparent,
              canvasColor: Colors.transparent,
              fontFamily: chat.fontFamily.isEmpty ? baseFont : chat.fontFamily,
              fontFamilyFallback: fonts,
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              hoverColor: Colors.transparent,
              textSelectionTheme: TextSelectionThemeData(selectionColor: _C.blue.withValues(alpha: .35), cursorColor: Colors.white),
            ),
            builder: (context, child) => RepaintBoundary(
              key: chatShotKey,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(chat.font / 14)),
                child: Directionality(textDirection: i18n.rtl ? TextDirection.rtl : TextDirection.ltr, child: child!),
              ),
            ),
            home: const _Quick(),
          );
        },
      );
}

class _Quick extends StatefulWidget {
  const _Quick();
  @override
  State<_Quick> createState() => _QuickState();
}

class _QuickState extends State<_Quick> with _Render<_Quick> {
  final input = TextEditingController();
  final focus = FocusNode();
  final scroll = ScrollController();
  /// 這次快速提問從 chat.msgs 的第幾則開始（還沒送出 = -1）
  int start = -1;
  String _spokenBase = '';
  String _lastShape = '';
  bool _shown = false;

  bool get open => start >= 0;

  @override
  void initState() {
    super.initState();
    trace('quick initState');
    // 開發用：KINTOUN_QUICK_ASK=問題 時，打開 4 秒後自己送出（Windows 上測試工具打字會被輸入法轉掉）
    final ask = Platform.environment['KINTOUN_QUICK_ASK'];
    if (ask != null) {
      Future.delayed(const Duration(seconds: 4), () {
        input.text = ask;
        _send();
        trace('asked');
      });
    }
    chat.heard.addListener(_heard);
    chat.addListener(_changed);
    Bridge.on('hide', (_) => Platform.isWindows ? const MethodChannel('goku/win').invokeMethod('hide') : _call('hide'));
    WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());
  }

  @override
  void dispose() {
    chat.heard.removeListener(_heard);
    chat.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {}); // home 是 const，聊天狀態變了要自己重畫
    // 回覆一直長：捲到最下面
    if (open && scroll.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });
    }
  }

  void _heard() {
    final t = chat.heard.value;
    if (t == null) return;
    final sep = _spokenBase.isEmpty || _spokenBase.endsWith(' ') ? '' : ' ';
    input.text = '$_spokenBase$sep$t';
    input.selection = TextSelection.collapsed(offset: input.text.length);
  }

  void _send() {
    final t = input.text.trim();
    if ((t.isEmpty && chat.files.isEmpty) || chat.busy) return;
    setState(() => start = start < 0 ? chat.msgs.length : start);
    input.clear();
    send(t);
  }

  void _close() => exit(0);

  /// 放大：請聊天視窗打開這段對話。AI 還在回答時視窗先藏起來（管家會叫 hide），回答完才結束
  void _expand() {
    Bridge.send({'cmd': 'expand'});
    if (!chat.busy) Future.delayed(const Duration(milliseconds: 400), () => exit(0));
  }

  /// 原生那邊要的形狀：視窗大小和每塊玻璃（x, y, w, h, 圓角）
  void _shape(double w, double h, List<List<double>> rects) {
    final key = '$w,$h,$rects';
    if (key == _lastShape) return;
    _lastShape = key;
    // Windows：視窗藏著時 Flutter 不會畫，等「畫完一格」會永遠等不到；第一次直接叫 setup 讓它顯示
    if (Platform.isWindows && !_shown) {
      _shown = true;
      _winSetup(w, h);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Platform.isWindows) {
        const MethodChannel('goku/win').invokeMethod('fit', {'w': w, 'h': h, 'minW': w, 'minH': h, 'zoom': 1.0});
      } else {
        _call('shape', {'w': w, 'h': h, 'rects': rects});
      }
    });
  }

  /// Windows：叫 runner 顯示視窗。程式剛開時 goku/win 可能還沒準備好，失敗就等一下再試
  Future<void> _winSetup(double w, double h, [int tries = 0]) async {
    try {
      await const MethodChannel('goku/win').invokeMethod('setup', {'w': w, 'h': h, 'minW': w, 'minH': h, 'zoom': 1.0, 'title': tr('筋斗雲')});
      trace('setup ok');
    } on MissingPluginException {
      trace('setup not ready ($tries)');
      if (tries < 50) {
        await Future.delayed(const Duration(milliseconds: 100));
        return _winSetup(w, h, tries + 1);
      }
    }
  }

  /// 現在要送去哪裡：接著哪段對話，或是哪個 AI＋哪個資料夾
  (String, String) get _target {
    final folder = chat.cwd.isEmpty ? '' : chat.cwd.split(RegExp(r'[/\\]')).where((x) => x.isNotEmpty).lastOrNull ?? chat.cwd;
    if (chat.id != null) {
      return (chat.title.isEmpty ? tr('之前的對話') : chat.title, '${tr('接著這段對話聊')} · ${chat.sourceName}');
    }
    return (chat.sourceName, folder.isEmpty ? tr('開新的對話') : '${tr('開新的對話')} · $folder');
  }

  @override
  Widget build(BuildContext context) {
    final w = open ? 640.0 : 620.0;
    final h = open ? 560.0 : 236.0;
    _shape(w, h, open ? [[0, 0, w, h, 30]] : [[0, 0, w, 56, 28], [0, 68, w, h - 68, 30]]);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Shortcuts(
        shortcuts: const {SingleActivator(LogicalKeyboardKey.escape): DismissIntent()},
        child: Actions(
          actions: {DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => _close())},
          // 在空白的地方按住拖動：移動視窗
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanStart: (_) => Platform.isWindows ? const MethodChannel('goku/win').invokeMethod('drag') : _call('drag'),
            child: open ? _panel(w, h) : _idle(w, h),
          ),
        ),
      ),
    );
  }

  // ── 還沒問：輸入框＋提示卡 ──
  Widget _idle(double w, double h) {
    final (title, sub) = _target;
    return Column(children: [
      _bubble(56, 28, Padding(padding: const EdgeInsetsDirectional.only(start: 22, end: 8), child: _field(big: true))),
      const SizedBox(height: 12),
      Expanded(
        child: _bubble(
          double.infinity,
          30,
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => focus.requestFocus(),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _targetIcon(46),
                  const SizedBox(height: 12),
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _s(20, w: FontWeight.w600, h: 1.3)),
                  const SizedBox(height: 6),
                  Text(sub, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: _s(14, c: _C.dim, h: 1.45)),
                  const SizedBox(height: 4),
                  Text(tr('按 Enter 送出，Esc 關閉'), style: _s(12, c: _C.faint, h: 1.3)),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  // ── 問了之後：回答面板 ──
  Widget _panel(double w, double h) {
    final list = start <= chat.msgs.length ? chat.msgs.sublist(start) : const <Msg>[];
    return _bubble(
      h,
      30,
      Stack(children: [
        Positioned.fill(
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(44, 58, 44, 84),
              children: [
                for (final m in list)
                  if (m.role == 'user')
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 16, left: 80),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(18)),
                        child: Text(m.parts.where((x) => x.type == 'text').map((x) => x.text).join('\n'), style: _s(14, h: 1.45)),
                      ),
                    )
                  else if (m.role == 'assistant')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final x in m.parts)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: switch (x.type) { 'tool' => _tool(x), 'ask' => _ask(x), _ => _md(x.text) },
                          ),
                      ]),
                    ),
                if (chat.busy && (list.isEmpty || list.last.role == 'user'))
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr('思考中…'), style: _s(14, c: _C.dim))),
              ],
            ),
          ),
        ),
        // 上面的按鈕：左邊關閉、右邊放大
        PositionedDirectional(start: 14, top: 14, child: _roundBtn(Icons.close, '關閉', _close)),
        PositionedDirectional(end: 14, top: 14, child: _roundBtn(Icons.open_in_full, '在聊天視窗打開', _expand)),
        // 下面的輸入列：＋、輸入框、麥克風
        PositionedDirectional(
          start: 14,
          end: 14,
          bottom: 14,
          child: Row(children: [
            _roundBtn(Icons.add, '加入檔案', _attach),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 40,
                padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: .12)),
                ),
                child: _field(big: false),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  /// 一塊玻璃：後面是系統畫的模糊，這裡只加一圈很淡的亮邊
  Widget _bubble(double h, double r, Widget child) => Container(
        height: h == double.infinity ? null : h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(r),
          border: Border.all(color: Colors.white.withValues(alpha: .14)),
          // 疊一層淡淡的深色，背後是白色的視窗時字也看得清楚（Windows 的壓克力比較亮，疊深一點）
          color: Platform.isWindows ? const Color(0x66000000) : const Color(0x38000000),
        ),
        child: child,
      );

  Widget _field({required bool big}) => Row(children: [
        Expanded(
          child: TextField(
            controller: input,
            focusNode: focus,
            autofocus: true,
            style: _s(big ? 19 : 14, h: 1.3),
            cursorColor: Colors.white,
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: tr(open ? '繼續問…' : '問點什麼…'),
              hintStyle: _s(big ? 19 : 14, c: _C.faint, h: 1.3),
            ),
            onSubmitted: (_) {
              _send();
              focus.requestFocus();
            },
          ),
        ),
        if (chat.files.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('📎 ${chat.files.length}', style: _s(12, c: _C.dim, h: 1.2)),
          ),
        if (chat.busy)
          _roundBtn(Icons.stop_rounded, '停止', () => Bridge.send({'cmd': 'stop'}), small: !big)
        else
          _roundBtn(chat.listening ? Icons.stop_circle_outlined : Icons.mic_none_rounded, chat.listening ? '停止語音輸入' : '語音輸入', () {
            _spokenBase = input.text;
            _call('dictate', chat.speechLang);
          }, small: !big, active: chat.listening),
      ]);

  Future<void> _attach() async {
    final r = await _call('pickFiles', 'files');
    if (r is List && r.isNotEmpty) {
      chat.files.addAll(r.cast<String>().where((f) => !chat.files.contains(f)));
      chat.notify();
    }
  }

  Widget _roundBtn(IconData ic, String tip, VoidCallback onTap, {bool small = false, bool active = false}) => Tooltip(
        message: tr(tip),
        child: GestureDetector(
          onTap: onTap,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Container(
              width: small ? 32 : 36,
              height: small ? 32 : 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? _C.blue : Colors.white.withValues(alpha: .12),
                border: Border.all(color: Colors.white.withValues(alpha: .14)),
              ),
              child: Icon(ic, size: small ? 17 : 19, color: Colors.white.withValues(alpha: .9)),
            ),
          ),
        ),
      );

  /// 提示卡上的圖示：來源的圖（使用者換過的）或系統圖示
  Widget _targetIcon(double size) {
    final src = chat.side.where((s) => s['id'] == chat.source).firstOrNull;
    final img = src?['image'] as String?;
    if (img != null && img.isNotEmpty && File(img).existsSync()) {
      return ClipRRect(borderRadius: BorderRadius.circular(size * .22), child: Image.file(File(img), width: size, height: size));
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .9), width: 3)),
      child: Icon(Icons.auto_awesome, size: size * .5, color: Colors.white.withValues(alpha: .9)),
    );
  }
}
