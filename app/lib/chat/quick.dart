part of '../chat.dart';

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

/// 一塊玻璃（畫布座標，左上角原點）
class _G {
  final double x, y, w, h, r, a;
  const _G(this.x, this.y, this.w, this.h, this.r, [this.a = 1]);
  Rect get rect => Rect.fromLTWH(x, y, w, h);
  _G lerp(_G b, double t) => _G(
        ui.lerpDouble(x, b.x, t)!,
        ui.lerpDouble(y, b.y, t)!,
        ui.lerpDouble(w, b.w, t)!.clamp(1, 4000),
        ui.lerpDouble(h, b.h, t)!.clamp(1, 4000),
        ui.lerpDouble(r, b.r, t)!.clamp(0, 400),
        ui.lerpDouble(a, b.a, t.clamp(0, 1))!.clamp(0, 1),
      );
  /// 以自己的中心縮放
  _G scaled(double k, double alpha) => _G(x + w * (1 - k) / 2, y + h * (1 - k) / 2, w * k, h * k, r * k, alpha);
  List<double> get list => [x, y, w, h, r, a];
}

enum _Q { idle, think, answer }

class _QuickState extends State<_Quick> with _Render<_Quick>, TickerProviderStateMixin {
  final input = TextEditingController();
  final focus = FocusNode();
  final scroll = ScrollController();
  /// 這次快速提問從 chat.msgs 的第幾則開始（還沒送出 = -1）
  int start = -1;
  String _spokenBase = '';

  // 畫布：macOS 是固定大小的透明視窗（玻璃在裡面變形）；Windows 視窗就是玻璃本身
  double cw = 720, ch = 720;
  String anchor = 'bottom';
  bool _ready = false;

  _Q state = _Q.idle;
  List<_G> _from = const [], _to = const [];
  bool _scaleMode = true; // 打開／關閉：整塊一起縮放；換狀態：玻璃變形、內容裁切
  late final AnimationController _ctl = AnimationController(vsync: this, duration: const Duration(milliseconds: 460))
    ..addListener(_tick);
  late final AnimationController _spin = AnimationController(vsync: this, duration: _dotsLoop);
  // 這個透明小視窗裡 Flutter 的動畫計時拿到的時間不會往前走，所以用自己的碼錶推動畫
  Timer? _timer, _spinTimer;
  Completer<void>? _done;

  Future<void> _run(Duration d) {
    _timer?.cancel();
    if (_done?.isCompleted == false) _done!.complete();
    final c = Completer<void>();
    _done = c;
    if (d == Duration.zero) {
      _ctl.value = 1;
      c.complete();
      return c.future;
    }
    final sw = Stopwatch()..start();
    _ctl.value = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 15), (t) {
      final v = (sw.elapsedMicroseconds / d.inMicroseconds).clamp(0.0, 1.0);
      _ctl.value = v;
      if (v >= 1) {
        t.cancel();
        if (!c.isCompleted) c.complete();
      }
    });
    return c.future;
  }

  void _spinning(bool on) {
    if (on == (_spinTimer != null)) return;
    _spinTimer?.cancel();
    _spinTimer = null;
    if (!on) return;
    final sw = Stopwatch()..start();
    _spinTimer = Timer.periodic(const Duration(milliseconds: 33), (_) => _spin.value = sw.elapsedMilliseconds / _dotsLoop.inMilliseconds % 1);
  }
  bool _leaving = false;
  bool _picking = false;
  Timer? _pickTimer;
  bool? _scrimOn;
  bool _moved = false;
  Completer<List<String>>? _clipWait;
  /// 剪貼簿裡有可以當附件的圖片或檔案：才顯示「貼上」那一列（打開時問一次）
  bool _clipHas = false;
  /// 送出問題的時間：還沒有回答（思考中）時點外面不關，除非等太久
  DateTime? _askedAt;
  static const _thinkLock = Duration(seconds: 60);

  /// 卡片上的動作（顯示的順序）：0 圖片、1 檔案、2 貼上、3 在聊天視窗打開
  List<int> get _acts => [0, 1, if (_clipHas) 2, 3];

  /// 玻璃四周留給影子的空間
  static const _pad = 50.0;

  /// 上面輸入框的高度：字多會換行，最多 [_inputLines] 行，再多就在框裡捲（跟 Siri 一樣往上長）
  double _inputH = 56;
  static const _inputLines = 5, _inputFont = 19.0, _inputLineH = _inputFont * 1.3;
  int _lines = 1;
  final _fieldKey = GlobalKey();
  final _fieldScroll = ScrollController();

  /// 輸入框＋下面的卡片（目前對話、幾個動作）總共多高
  double get _idleH => _inputH + 12 + 56 + _acts.length * 46 + 22;

  /// 字改了：算現在幾行（用輸入框真正的寬度），行數變了就讓玻璃長高／變矮
  void _measureInput() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
      if (!mounted || box == null || !box.hasSize) return;
      // 用輸入框裡真正排字的那一層：字型要含主題補上的（只用 _s 量會比實際窄，換行了框卻沒長高）
      RenderEditable? ed;
      void find(RenderObject o) {
        if (ed != null) return;
        if (o is RenderEditable) {
          ed = o;
          return;
        }
        o.visitChildren(find);
      }
      find(box);
      final e = ed;
      final t = input.text;
      final tp = TextPainter(
        text: TextSpan(text: t.endsWith('\n') || t.isEmpty ? '$t ' : t, style: e?.text?.style ?? _s(_inputFont, h: 1.3)),
        textDirection: Directionality.of(context),
        textScaler: e?.textScaler ?? TextScaler.noScaling,
      )..layout(maxWidth: math.max(1, (e != null && e.hasSize ? e.size.width : box.size.width) - 4));
      final n = tp.computeLineMetrics().length;
      tp.dispose();
      // 多行時上下多留一點，第一行不要貼著玻璃邊
      final h = 56 + (n.clamp(1, _inputLines) - 1) * _inputLineH + (n > 1 ? 14 : 0);
      if (n == _lines && (h - _inputH).abs() < .5) return;
      setState(() => _lines = n);
      if ((h - _inputH).abs() < .5) return;
      _inputH = h;
      if (_ready && state == _Q.idle && !_leaving) _go(_Q.idle, d: const Duration(milliseconds: 260));
    });
  }

  /// 現在點到外面要不要關：設定有開，而且不是「思考中、還沒等太久」
  bool get _autoClose {
    if (!chat.quickAutoClose) return false;
    final t = _askedAt;
    return !(state == _Q.think && chat.busy && t != null && DateTime.now().difference(t) < _thinkLock);
  }

  /// 這段時間內視窗失去焦點不算點到外面（選檔視窗、麥克風權限詢問）
  void _hold([Duration d = const Duration(seconds: 20)]) {
    _picking = true;
    _pickTimer?.cancel();
    _pickTimer = Timer(d, () => _picking = false);
  }

  void _release() {
    _pickTimer?.cancel();
    _pickTimer = Timer(const Duration(milliseconds: 400), () => _picking = false);
  }
  DateTime _born = DateTime.now();

  bool get open => start >= 0;
  bool get _anim => chat.quickAnim;

  // Siri 的彈出：快一點、尾巴稍微超過再回來
  static const _pop = Cubic(.2, 1.28, .38, 1);
  static const _soft = Cubic(.3, 0, .2, 1);

  @override
  void initState() {
    super.initState();
    trace('quick initState');
    // 開發用：KINTOUN_QUICK_ASK=問題 時，打開 4 秒後自己送出（Windows 上測試工具打字會被輸入法轉掉）；
    // 用 | 分開可以接著問，每題隔 10 秒
    final ask = Platform.environment['KINTOUN_QUICK_ASK'];
    for (final (n, q) in (ask?.split('|') ?? const <String>[]).indexed) {
      Future.delayed(Duration(seconds: 4 + n * 10), () {
        input.text = q;
        _send();
        trace('asked');
      });
    }
    // 開發用：KINTOUN_QUICK_DRAFT=文字 打開後先填進輸入框，不送出（README 截圖）
    final draft = Platform.environment['KINTOUN_QUICK_DRAFT'];
    if (draft != null) Future.delayed(const Duration(milliseconds: 1500), () => input.text = draft);
        chat.heard.addListener(_heard);
    input.addListener(_measureInput);
    chat.addListener(_changed);
    quickBlur = _blur;
    quickHistory = _grew;
    quickOutside = () {
      if (_autoClose && !_leaving) _dismiss();
    };
    Bridge.on('clipFiles', (a) {
      final c = _clipWait;
      _clipWait = null;
      if (c != null && !c.isCompleted) c.complete(a is List ? a.map((x) => '$x').toList() : const <String>[]);
    });
    if (Platform.isWindows) {
      const MethodChannel('goku/win').setMethodCallHandler((c) async {
        if (c.method == 'blur') _blur();
      });
    }
    // 剪貼簿有沒有圖片或檔案：有才加上「貼上」那一列。管家剛打開時要先讀對話清單，回得比較慢，
    // 所以不等它：卡片先出來，知道有的話那一列再長出來
    Bridge.on('clipHas', (a) {
      final has = a == true;
      if (has == _clipHas || !mounted) return;
      _clipHas = has;
      if (_ready && state == _Q.idle && !_leaving) {
        _go(_Q.idle);
      } else {
        setState(() {});
      }
    });
    Bridge.send({'cmd': 'clipHas'});
    Bridge.on('hide', (_) => _hideWin());
    Bridge.on('reshow', (_) => _reshow());
    // 開發用：KINTOUN_HOVER_AT=x,y;x,y…（畫面座標）打開 5 秒後依序把滑鼠移過去，記下系統的游標
    final hv = Platform.environment['KINTOUN_HOVER_AT'], hl = Platform.environment['KINTOUN_PRESS_LOG'];
    if (hv != null && hl != null) {
      Future.delayed(const Duration(seconds: 5), () async {
        File(hl).writeAsStringSync('start\n', mode: FileMode.append);
        final b = GestureBinding.instance;
        b.handlePointerEvent(const PointerAddedEvent(position: Offset(1, 1), kind: PointerDeviceKind.mouse));
        for (final pt in hv.split(';')) {
          final v = pt.split(',').map(double.parse).toList();
          final pos = Offset(v[0], v[1]);
          b.handlePointerEvent(PointerHoverEvent(position: pos, kind: PointerDeviceKind.mouse));
          await Future.delayed(const Duration(milliseconds: 400));
          String c;
          try {
            c = '${await _call('cursorName')}';
          } catch (e) {
            c = 'err $e';
          }
          File(hl).writeAsStringSync('$pt -> $c\n', mode: FileMode.append);
        }
      });
    }
    _init();
  }

  Future<void> _init() async {
    if (Platform.isMacOS) {
      try {
        final r = await _call('quickInfo').timeout(const Duration(seconds: 2));
        trace('quickInfo $r');
        if (r is Map) {
          anchor = '${r['anchor'] ?? 'bottom'}';
          cw = (r['w'] as num? ?? 720).toDouble();
          ch = (r['h'] as num? ?? 720).toDouble();
        }
      } catch (e) {
        trace('quickInfo failed $e');
      }
    }
    _ready = true;
    // 打開：從小一點、透明開始彈出來
    try {
      final g = _geo(_Q.idle), from = [for (final x in g) x.scaled(.86, 0)];
      if (Platform.isWindows) {
        // 第一次畫玻璃要半秒以上（準備著色器）。後面的模糊是另一個視窗、馬上就會出現，
        // 所以先用幾乎看不見的玻璃畫一格（要大於 .01，不然影子和內容不會畫），畫好了才開始彈，不然會先看到一塊灰底
        setState(() {
          _from = [for (final x in from) x.withA(.012)];
          _to = g;
        });
        await _winSetup(g.first.w + _pad * 2, _idleH + _pad * 2); // 視窗有了大小，內容才真的會畫
        if (!mounted) return;
        for (var i = 0; i < 2; i++) {
          setState(() => _from = [for (final x in from) x.withA(.012 + i * .008)]); // 第二格也會慢一點，一起先畫掉
          await _drawn().timeout(const Duration(seconds: 3), onTimeout: () {});
          if (!mounted) return;
        }
        _born = DateTime.now();
      }
      // 等的時候可能已經送出問題、換成別的狀態了
      if (state == _Q.idle && !_leaving) _go(_Q.idle, from: from, scale: true);
    } catch (e, st) {
      trace('go failed $e $st');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());
  }

  /// 等到現在的畫面真的畫好。畫圖的執行緒照順序做事：這一格交出去之後再請它畫一張 1×1 的圖，
  /// 圖好了，前面那一格一定也好了（Flutter 自己的「第一格畫好」指的是前面的空白格，不準）
  Future<void> _drawn() async {
    await WidgetsBinding.instance.endOfFrame;
    final r = ui.PictureRecorder();
    Canvas(r).drawPaint(Paint());
    final pic = r.endRecording();
    (await pic.toImage(1, 1)).dispose();
    pic.dispose();
  }

  @override
  void dispose() {
    chat.heard.removeListener(_heard);
    chat.removeListener(_changed);
    if (quickBlur == _blur) quickBlur = null;
    if (quickHistory == _grew) quickHistory = null;
    quickOutside = null;
    _pickTimer?.cancel();
    _timer?.cancel();
    _spinTimer?.cancel();
    _ctl.dispose();
    _spin.dispose();
    input.removeListener(_measureInput);
    _fieldScroll.dispose();
    super.dispose();
  }

  // ── 形狀 ──

  /// 這個狀態要的玻璃（畫布座標）
  List<_G> _geo(_Q q) {
    final win = Platform.isWindows;
    const m = _pad; // 留給影子：影子最遠擴到玻璃外 44，畫布邊緣不能切到它，不然會出現一條硬邊
    // 每個狀態的大小
    final (bw, bh) = switch (q) { _Q.idle => (620.0, _idleH), _Q.think => (210.0, 46.0), _Q.answer => (440.0, 600.0) };
    // Windows：畫布就是這個狀態的大小，四周加上影子的空間
    final W = win ? bw + m * 2 : cw, H = win ? bh + m * 2 : ch;
    final x0 = (W - bw) / 2;
    // 貼著人物那一邊：在人物上面就貼底、在下面就貼頂
    double top(double h) => win ? m : switch (anchor) { 'top' => m, 'center' => (H - h) / 2, _ => H - m - h };
    switch (q) {
      case _Q.idle:
        final y = top(_idleH);
        return [_G(x0, y, 620, _inputH, 28), _G(x0, y + _inputH + 12, 620, _idleH - _inputH - 12, 30)];
      case _Q.think:
        // 小膠囊放在輸入框原本的位置
        final y = win ? m : top(_idleH) + 5;
        return [_G((W - 210) / 2, y, 210, 46, 23)];
      case _Q.answer:
        return [_G((W - 440) / 2, top(600), 440, 600, 34)];
    }
  }

  List<_G> get _cur {
    final t = _ctl.value;
    final f = _from, to = _to;
    final n = math.max(f.length, to.length);
    if (n == 0) return const [];
    _G at(List<_G> l, int i) => i < l.length ? l[i] : _G(l.last.x, l.last.y, l.last.w, l.last.h, l.last.r, 0);
    // 透明度不要超過再回來（只讓大小有彈性）
    final ta = t.clamp(0.0, 1.0);
    return [
      for (var i = 0; i < n; i++)
        if (f.isEmpty) at(to, i) else at(f, i).lerp(at(to, i), _curve.transform(t)).withA(ui.lerpDouble(at(f, i).a, at(to, i).a, _soft.transform(ta))!),
    ];
  }

  Curve get _curve => _leaving ? _soft : _pop;

  void _go(_Q q, {List<_G>? from, bool scale = false, Duration? d}) {
    state = q;
    _from = from ?? (_to.isEmpty ? const [] : _cur);
    _to = _geo(q);
    _scaleMode = scale;
    // Windows：視窗直接換成這個狀態的大小
    if (Platform.isWindows) _winFit(_to.first.w, q == _Q.idle ? _idleH : _to.first.h, screen: q == _Q.answer);
    _run(_anim ? (d ?? const Duration(milliseconds: 460)) : Duration.zero);
    setState(() {});
  }

  /// 每一格：告訴系統玻璃要擺哪（後面的模糊只能鋪在玻璃底下）
  void _tick() {
    if (Platform.isWindows) {
      final r = [for (final g in _cur) ...[g.x, g.y, g.w, g.h, math.min(g.r, math.min(g.w, g.h) / 2), g.a]];
      const MethodChannel('goku/win').invokeMethod('shape', r).catchError((_) => null); // 剛開時 runner 可能還沒準備好
      return;
    }
    if (!Platform.isMacOS) return;
    if (_ctl.isCompleted) trace('shape ${_cur.map((g) => g.list.map((v) => v.round()).toList()).toList()}');
    final rects = [for (final g in _cur) g.list];
    _call('shape', {'rects': rects, 'final': _ctl.isCompleted});
  }

  void _winFit(double w, double h, {bool screen = false}) {
    w += _pad * 2;
    h += _pad * 2;
    const MethodChannel('goku/win').invokeMethod('fit', {'pad': _pad, 'w': w, 'h': h, 'minW': w, 'minH': h, 'zoom': 1.0, 'screen': screen ? 1.0 : 0.0});
  }

  /// Windows：叫 runner 顯示視窗。程式剛開時 goku/win 可能還沒準備好，失敗就等一下再試
  Future<void> _winSetup(double w, double h, [int tries = 0]) async {
    try {
      await const MethodChannel('goku/win').invokeMethod('setup', {'pad': _pad, 'w': w, 'h': h, 'minW': w, 'minH': h, 'zoom': 1.0, 'title': tr('Kumohane AI')});
      trace('setup ok');
      _tick();
    } on MissingPluginException {
      trace('setup not ready ($tries)');
      if (tries < 50) {
        await Future.delayed(const Duration(milliseconds: 100));
        return _winSetup(w, h, tries + 1);
      }
    }
  }

  // ── 狀態 ──

  /// 這次問的訊息裡，AI 已經有東西可以看了嗎（文字、工具、權限詢問）
  bool get _hasAnswer {
    if (!open) return false;
    for (final m in chat.msgs.skip(start)) {
      if (m.role == 'assistant' && m.parts.any((p) => p.type != 'text' || p.text.trim().isNotEmpty)) return true;
    }
    return false;
  }

  void _changed() {
    if (!mounted || !_ready || _leaving || _jumping) return;
    // 轉圈的點點：AI 在想的時候才轉
    _spinning(chat.busy);
    // 點到外面就關：鋪一層接點擊的透明視窗，免得點到桌面（macOS 會把視窗都推開）
    if (Platform.isMacOS && _scrimOn != chat.quickAutoClose) {
      _scrimOn = chat.quickAutoClose;
      _call('scrim', _scrimOn);
    }
    // 語音輸入結束了：恢復「點到外面就關」
    if (_wasListening && !chat.listening) _release();
    _wasListening = chat.listening;
    final want = !open ? _Q.idle : (_hasAnswer || (!chat.busy && state != _Q.idle) ? _Q.answer : (state == _Q.answer ? _Q.answer : _Q.think));
    if (want != state) {
      // 第一次有回答：搬到螢幕中間偏上（跟 Siri 一樣）
      if (want == _Q.answer && !_moved) {
        _moved = true;
        anchor = 'center';
        if (Platform.isMacOS) {
          _jump();
          return;
        }
      }
      _go(want, d: want == _Q.answer ? const Duration(milliseconds: 520) : const Duration(milliseconds: 380));
      if (want == _Q.answer) WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());
    } else {
      setState(() {}); // home 是 const，聊天狀態變了要自己重畫
    }
    // 回覆一直長：捲到最下面
    if (state == _Q.answer && scroll.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });
    }
  }

  bool _wasListening = false;
  bool _jumping = false;

  /// macOS 第一次有回答：思考的小膠囊先收起來，視窗一次搬到螢幕中間偏上，回答面板再彈出來。
  /// 不用系統動畫一路滑過去：視窗邊移動邊畫圖，畫圖引擎會拿不到畫布而當掉
  Future<void> _jump() async {
    _jumping = true;
    try {
      final cur = _cur;
      _from = cur;
      _to = [for (final g in cur) g.scaled(.9, 0)];
      _scaleMode = true;
      await _run(_anim ? const Duration(milliseconds: 140) : Duration.zero);
      if (!mounted || _leaving) return;
      await _call('quickScreen');
      await _drawn().timeout(const Duration(seconds: 1), onTimeout: () {});
    } catch (e) {
      trace('jump failed $e');
    } finally {
      _jumping = false;
    }
    if (!mounted || _leaving) return;
    final g = _geo(_Q.answer);
    _go(_Q.answer, from: [for (final x in g) x.scaled(.86, 0)], scale: true, d: const Duration(milliseconds: 520));
    WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());
    _changed();
  }

  void _heard() {
    final t = chat.heard.value;
    if (t == null) return;
    final sep = _spokenBase.isEmpty || _spokenBase.endsWith(' ') ? '' : ' ';
    input.text = '$_spokenBase$sep$t';
    input.selection = TextSelection.collapsed(offset: input.text.length);
  }

  /// 舊對話還沒讀完就先問了：前面補進來的舊內容不要出現在面板裡
  void _grew(int n) {
    if (start >= 0) start += n;
  }

  void _send() {
    final t = input.text.trim();
    if ((t.isEmpty && chat.files.isEmpty) || chat.busy) return;
    start = start < 0 ? chat.msgs.length : start;
    _askedAt = DateTime.now();
    input.clear();
    send(t);
    _changed();
  }

  // ── 離開 ──

  /// 收起來的動畫，跑完再做 then
  Future<void> _out(VoidCallback then) async {
    if (_leaving) return;
    _leaving = true;
    if (Platform.isMacOS && _scrimOn == true) _call('scrim', false);
    final cur = _cur;
    state = state;
    _from = cur;
    _to = [for (final g in cur) g.scaled(.92, 0)];
    _scaleMode = true;
    await _run(_anim ? const Duration(milliseconds: 170) : Duration.zero);
    then();
  }

  void _close() => _out(() => exit(0));

  /// 點到外面：關掉。AI 還在回答就先藏起來，回答完管家會自己結束
  void _dismiss() => _out(() {
        Bridge.send({'cmd': 'dismiss'});
        if (!chat.busy) Future.delayed(const Duration(milliseconds: 300), () => exit(0));
      });

  void _blur() {
    if (!_autoClose || _picking || _leaving) return;
    if (DateTime.now().difference(_born) < const Duration(milliseconds: 800)) return; // 剛打開時系統切換焦點，不算
    _dismiss();
  }

  /// 收起來之後 AI 要問權限：視窗叫回來，回答面板重新彈出
  void _reshow() {
    if (!_leaving) return;
    _leaving = false;
    _born = DateTime.now();
    _scrimOn = null;
    if (Platform.isWindows) {
      const MethodChannel('goku/win').invokeMethod('show');
    } else {
      _call('show');
    }
    final g = _geo(_Q.answer);
    _go(_Q.answer, from: [for (final x in g) x.scaled(.86, 0)], scale: true);
    _changed();
  }

  void _hideWin() => Platform.isWindows ? const MethodChannel('goku/win').invokeMethod('hide') : _call('hide');

  /// 放大：請聊天視窗打開這段對話。AI 還在回答時視窗先藏起來（管家會叫 hide），回答完才結束
  void _expand() => _out(() {
        Bridge.send({'cmd': 'expand'});
        if (!chat.busy) Future.delayed(const Duration(milliseconds: 400), () => exit(0));
      });

  /// 現在要送去哪裡：接著哪段對話，或是哪個 AI＋哪個資料夾
  (String, String) get _target {
    final folder = chat.cwd.isEmpty ? '' : chat.cwd.split(RegExp(r'[/\\]')).where((x) => x.isNotEmpty).lastOrNull ?? chat.cwd;
    if (chat.id != null) {
      return (chat.title.isEmpty ? tr('之前的對話') : chat.title, '${tr('接著這段對話聊')} · ${chat.sourceName}');
    }
    return (chat.sourceName, folder.isEmpty ? tr('開新的對話') : '${tr('開新的對話')} · $folder');
  }

  // ── 畫面 ──

  @override
  Widget build(BuildContext context) {
    if (!_ready || _to.isEmpty) return const SizedBox.shrink();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Shortcuts(
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.escape): const DismissIntent(),
          for (final (i, k) in [LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4].indexed)
            SingleActivator(k, meta: Platform.isMacOS, control: !Platform.isMacOS): _QuickAct(i),
          SingleActivator(LogicalKeyboardKey.keyV, meta: Platform.isMacOS, control: !Platform.isMacOS): const _QuickPaste(),
        },
        child: Actions(
          actions: {
            DismissIntent: CallbackAction<DismissIntent>(onInvoke: (_) => _close()),
            _QuickAct: CallbackAction<_QuickAct>(onInvoke: (a) => _action(a.i)),
            _QuickPaste: CallbackAction<_QuickPaste>(onInvoke: (_) => _paste()),
          },
          child: AnimatedBuilder(
            animation: Listenable.merge([_ctl, _spin]),
            builder: (context, _) {
              final cur = _cur;
              final t = _ctl.value;
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                // 點到玻璃外面（透明的地方）：關掉
                onTapUp: (d) {
                  if (_autoClose && !cur.any((g) => g.rect.contains(d.localPosition))) _dismiss();
                },
                child: Stack(clipBehavior: Clip.none, children: [
                  for (var i = 0; i < cur.length; i++) _glass(cur[i], i < _to.length ? _to[i] : null, i, t),
                ]),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 一塊玻璃：深色漸層（上深下淺，跟 Siri 一樣）＋下緣比較亮的一圈邊，裡面放內容
  Widget _glass(_G g, _G? target, int i, double t) {
    final content = target == null ? null : _content(i, target);
    // 內容的透明度：打開／關閉跟著玻璃；換狀態時等玻璃長到一半才淡入
    final ca = _scaleMode ? g.a : ((t - .42) / .58).clamp(0.0, 1.0) * g.a;
    final k = _scaleMode && target != null ? g.w / target.w : 1.0;
    return Positioned(
      left: g.x,
      top: g.y,
      width: g.w,
      height: g.h,
      child: IgnorePointer(
        ignoring: _leaving,
        child: CustomPaint(
          painter: _GlassPaint(g.r, g.a, Platform.isWindows, shadow: true),
          foregroundPainter: _RimPaint(g.r, g.a),
          // 拖動視窗只在玻璃的空白處：放在內容「下面」，按鈕、輸入框會先接到點擊。
          // （以前整塊都拖得動，滑鼠按下時晃 2 像素就變成拖視窗，按鈕按不下去）
          child: Stack(fit: StackFit.expand, children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => Platform.isWindows ? const MethodChannel('goku/win').invokeMethod('drag') : _call('drag'),
            ),
            if (content != null && ca > .01)
              ClipRRect(
                    borderRadius: BorderRadius.circular(g.r),
                    child: Opacity(
                      // Windows 不要到 1：完全不透明會換一種畫法，要重新準備，畫面會停住快半秒
                      opacity: Platform.isWindows ? math.min(ca, .996) : ca,
                      child: OverflowBox(
                        alignment: anchor == 'top' ? Alignment.topCenter : (_scaleMode ? Alignment.center : Alignment.bottomCenter),
                        minWidth: target!.w,
                        maxWidth: target.w,
                        minHeight: target.h,
                        maxHeight: target.h,
                        child: Transform.scale(scale: k, child: content),
                      ),
                    ),
                  ),
          ]),
        ),
      ),
    );
  }

  Widget? _content(int i, _G target) => switch (state) {
        _Q.idle => i == 0 ? _inputPill() : _card(),
        _Q.think => _thinking(),
        _Q.answer => _panel(),
      };

  // ── 還沒問：輸入框＋提示卡 ──
  Widget _inputPill() => Padding(
        padding: const EdgeInsetsDirectional.only(start: 16, end: 10),
        child: Row(children: [
          ..._thumbs(),
          const SizedBox(width: 8),
          Expanded(child: _field(big: true)),
        ]),
      );

  /// 已經放進來的附件：圖片顯示縮圖、其他顯示檔案圖示；點一下拿掉
  List<Widget> _thumbs() => [
        for (final f in chat.files.take(4))
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: Tooltip(
              message: '${f.split(RegExp(r'[/\\]')).last}\n${tr('點一下拿掉')}',
              child: GestureDetector(
                onTap: () {
                  chat.files.remove(f);
                  chat.notify();
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 34,
                    height: 34,
                    color: Colors.white.withValues(alpha: .12),
                    child: RegExp(r'\.(png|jpe?g|gif|webp|heic|bmp|tiff?)$', caseSensitive: false).hasMatch(f)
                        ? Image.file(File(f), fit: BoxFit.cover, cacheWidth: 68, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined, size: 18))
                        : Icon(Icons.insert_drive_file_outlined, size: 18, color: Colors.white.withValues(alpha: .85)),
                  ),
                ),
              ),
            ),
          ),
        if (chat.files.length > 4) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: Text('+${chat.files.length - 4}', style: _s(13, c: Colors.white.withValues(alpha: .7), h: 1.2))),
      ];

  /// 卡片：上面一行寫接下來跟哪段對話聊，下面是四個動作（像 Siri 的 Applications／Files…）
  Widget _card() {
    final (title, sub) = _target;
    final key = Platform.isMacOS ? '⌘' : 'Ctrl+';
    const all = [
      (Icons.photo_outlined, '圖片'),
      (Icons.folder_outlined, '檔案'),
      (Icons.content_paste_rounded, '貼上剪貼簿的圖片或檔案'),
      (Icons.open_in_full_rounded, '在聊天視窗打開'),
    ];
    final acts = [for (final a in _acts) all[a]];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 34,
          child: Row(children: [
            const SizedBox(width: 12),
            _targetIcon(20),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: title, style: _s(13, w: FontWeight.w600, c: Colors.white.withValues(alpha: .9), h: 1.2)),
                  TextSpan(text: '  ·  $sub', style: _s(13, c: Colors.white.withValues(alpha: .6), h: 1.2)),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(tr('Enter 送出'), style: _s(12, c: Colors.white.withValues(alpha: .4), h: 1.2)),
            const SizedBox(width: 12),
          ]),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: Container(height: 1, color: Colors.white.withValues(alpha: .1))),
        for (final (i, (ic, label)) in acts.indexed) _actRow(ic, tr(label), '$key${i + 1}', () => _action(i)),
      ]),
    );
  }

  Widget _actRow(IconData ic, String label, String key, VoidCallback onTap) => _HoverRow(
        onTap: onTap,
        child: Row(children: [
          const SizedBox(width: 14),
          Icon(ic, size: 22, color: Colors.white.withValues(alpha: .92)),
          const SizedBox(width: 18),
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _s(16, h: 1.2))),
          Text(key, textDirection: TextDirection.ltr, style: _s(14, c: Colors.white.withValues(alpha: .38), h: 1.2)),
          const SizedBox(width: 14),
        ]),
      );

  /// 第 n 列（⌘1…）：照現在顯示的列換成哪個動作
  void _action(int n) {
    if (_leaving || n >= _acts.length) return;
    switch (_acts[n]) {
      case 0:
        _attach(images: true);
      case 1:
        _attach();
      case 2:
        _paste(onlyFiles: true);
      case 3:
        _expand();
    }
  }

  /// 貼上：剪貼簿有圖片或檔案就當附件；沒有就照一般文字貼上（onlyFiles 時什麼都不做）
  Future<void> _paste({bool onlyFiles = false}) async {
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

  // ── 送出後、還沒有回答：小膠囊＋轉圈的點點 ──
  Widget _thinking() => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(width: 20, height: 20, child: CustomPaint(painter: _DotsPaint(_spin.value, Colors.white))),
        const SizedBox(width: 9),
        Text(tr('思考中…'), style: _s(14, c: Colors.white.withValues(alpha: _DotsPaint.textAlpha(_spin.value)), h: 1.2)),
      ]);

  // ── 有回答了：直立的面板 ──
  Widget _panel() {
    final list = start >= 0 && start <= chat.msgs.length ? chat.msgs.sublist(start) : const <Msg>[];
    return Stack(children: [
      Positioned.fill(
        child: ShaderMask(
          // 上下邊緣淡出，跟 Siri 一樣字捲到邊會慢慢消失
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
            stops: [0, .1, .84, .95],
          ).createShader(r),
          blendMode: BlendMode.dstIn,
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(26, 64, 26, 90),
              children: [
                for (final m in list)
                  if (m.role == 'user')
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 22, left: 70),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13), borderRadius: BorderRadius.circular(18)),
                        child: Text(m.parts.where((x) => x.type == 'text').map((x) => x.text).join('\n'), style: _s(14, h: 1.4)),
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
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: const Row(children: [_Dots(color: Colors.white, size: 18, label: true)]),
                  ),
              ],
            ),
          ),
        ),
      ),
      // 上面的按鈕：左邊關閉、右邊放大
      PositionedDirectional(start: 14, top: 14, child: _roundBtn(Icons.close_rounded, '關閉', _close)),
      PositionedDirectional(end: 14, top: 14, child: _roundBtn(Icons.open_in_full_rounded, '在聊天視窗打開', _expand)),
      // 下面的輸入列：＋、輸入框、麥克風
      PositionedDirectional(
        start: 14,
        end: 14,
        bottom: 14,
        child: Row(children: [
          _roundBtn(Icons.add_rounded, '加入檔案', _attach),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 38,
              padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: Colors.white.withValues(alpha: .13)),
              ),
              child: _field(big: false),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _field({required bool big}) {
    final field = TextField(
      key: big ? _fieldKey : null,
      controller: input,
      focusNode: focus,
      autofocus: true,
      // 大輸入框可以多行（最多 5 行，再多在框裡捲）；Enter 送出、Shift+Enter 換行，由外面的 Focus 處理
      minLines: 1,
      maxLines: big ? _inputLines : 1,
      scrollController: big ? _fieldScroll : null,
      style: _s(big ? _inputFont : 14, h: 1.3),
      cursorColor: Colors.white,
      decoration: InputDecoration(
        isDense: true,
        border: InputBorder.none,
        hintText: tr(open ? '繼續問…' : '問點什麼…'),
        hintStyle: _s(big ? _inputFont : 14, c: Colors.white.withValues(alpha: .45), h: 1.3),
      ),
      onSubmitted: (_) {
        _send();
        focus.requestFocus();
      },
    );
    return Row(children: [
        Expanded(
          child: !big
              ? field
              : Focus(
                  onKeyEvent: (n, e) {
                    // 送出鍵照設定：Enter 送出（Shift+Enter 換行），或 ⌘／Ctrl+Enter 送出；輸入法選字時不送
                    final kb = HardwareKeyboard.instance;
                    final want = chat.sendKey == 'mod_enter' ? (kb.isMetaPressed || kb.isControlPressed) : !kb.isShiftPressed;
                    if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.enter && want && !input.value.composing.isValid) {
                      _send();
                      focus.requestFocus();
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: ScrollbarTheme(
                    data: ScrollbarThemeData(
                      thumbColor: WidgetStatePropertyAll(Colors.white.withValues(alpha: .35)),
                      thickness: const WidgetStatePropertyAll(4),
                      radius: const Radius.circular(2),
                    ),
                    child: Scrollbar(
                      controller: _fieldScroll,
                      thumbVisibility: _lines > _inputLines,
                      child: Padding(padding: EdgeInsetsDirectional.only(end: _lines > _inputLines ? 10 : 0), child: field),
                    ),
                  ),
                ),
        ),
        if (chat.files.isNotEmpty && !big) // 大輸入框左邊已經有縮圖了
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('📎 ${chat.files.length}', style: _s(12, c: Colors.white.withValues(alpha: .7), h: 1.2)),
          ),
        if (chat.busy)
          _roundBtn(Icons.stop_rounded, '停止', () => Bridge.send({'cmd': 'stop'}), small: !big, plain: big)
        else
          _roundBtn(chat.listening ? Icons.stop_circle_outlined : Icons.mic_none_rounded, chat.listening ? '停止語音輸入' : '語音輸入', () {
            _spokenBase = input.text;
            // 開始語音輸入時系統可能跳出權限詢問或「沒有麥克風」的提示，搶走焦點也不要關掉
            if (!chat.listening) _hold();
            _call('dictate', chat.speechLang);
          }, small: !big, active: chat.listening, plain: big),
      ]);
  }

  Future<void> _attach({bool images = false}) async {
    _hold(const Duration(minutes: 10)); // 選檔視窗會搶走焦點，這時候不要自動關掉
    try {
      final r = await _call('pickFiles', images ? 'images' : 'files');
      if (r is List && r.isNotEmpty) {
        chat.files.addAll(r.cast<String>().where((f) => !chat.files.contains(f)));
        chat.notify();
      }
    } finally {
      _release();
      focus.requestFocus();
    }
  }

  /// 圓形的玻璃按鈕（plain：只有圖示，像 Siri 輸入框右邊的麥克風）
  Widget _roundBtn(IconData ic, String tip, VoidCallback onTap, {bool small = false, bool active = false, bool plain = false}) {
    final d = small ? 30.0 : 34.0;
    return Tooltip(
      message: tr(tip),
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            width: d,
            height: d,
            decoration: plain && !active
                ? null
                : BoxDecoration(
                    shape: BoxShape.circle,
                    color: active ? _C.blue : Colors.white.withValues(alpha: .13),
                    gradient: active
                        ? null
                        : LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.white.withValues(alpha: .18), Colors.white.withValues(alpha: .07)],
                          ),
                    border: Border.all(color: Colors.white.withValues(alpha: .16)),
                  ),
            child: Icon(ic, size: small ? 17 : 20, color: Colors.white.withValues(alpha: .92)),
          ),
        ),
      ),
    );
  }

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
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: .92), width: 3)),
      child: Icon(Icons.auto_awesome, size: size * .5, color: Colors.white.withValues(alpha: .92)),
    );
  }
}

/// 快速提問的視窗失去焦點（點到別的地方）時叫這個
VoidCallback? quickBlur;
void Function(int)? quickHistory;

/// 點到快速提問外面（macOS 鋪在下面的透明視窗）時叫這個
VoidCallback? quickOutside;

class _QuickAct extends Intent {
  final int i;
  const _QuickAct(this.i);
}

class _QuickPaste extends Intent {
  const _QuickPaste();
}

/// 卡片上的一列：滑鼠移過去淡淡亮起來
class _HoverRow extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const _HoverRow({required this.child, required this.onTap});
  @override
  State<_HoverRow> createState() => _HoverRowState();
}

class _HoverRowState extends State<_HoverRow> {
  bool hover = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => hover = true),
        onExit: (_) => setState(() => hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            height: 46,
            decoration: BoxDecoration(color: hover ? Colors.white.withValues(alpha: .09) : null, borderRadius: BorderRadius.circular(12)),
            child: widget.child,
          ),
        ),
      );
}

extension on _G {
  _G withA(double a) => _G(x, y, w, h, r, a);
}

/// 玻璃的顏色：上面深、往下越來越透明（後面是系統的模糊）
class _GlassPaint extends CustomPainter {
  final double r, a;
  final bool win, shadow;
  _GlassPaint(this.r, this.a, this.win, {this.shadow = false});
  @override
  void paint(Canvas c, Size s) {
    final rr = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(math.min(r, math.min(s.width, s.height) / 2)));
    // 陰影（只畫在玻璃外面，不然會把玻璃弄髒）：一層大而淡、一層小而貼近，像 Siri 浮在桌面上
    if (shadow && a > .01) {
      c.save();
      c.clipPath(Path.combine(PathOperation.difference, Path()..addRect((Offset.zero & s).inflate(120)), Path()..addRRect(rr.deflate(.5))));
      // 模糊大約擴到 3 倍 sigma：12 → 36，再往下移 8，最多 44，畫布留了 50
      c.drawRRect(rr.shift(const Offset(0, 8)), Paint()
        ..color = Colors.black.withValues(alpha: .40 * a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
      c.drawRRect(rr.shift(const Offset(0, 2)), Paint()
        ..color = Colors.black.withValues(alpha: .18 * a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      c.restore();
    }
    final top = win ? .78 : .66, bottom = win ? .40 : .10;
    c.drawRRect(
      rr,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.black.withValues(alpha: top * a), Colors.black.withValues(alpha: (top + bottom) / 2 * a), Colors.black.withValues(alpha: bottom * a)],
          stops: const [0, .45, 1],
        ).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(_GlassPaint o) => o.r != r || o.a != a || o.shadow != shadow;
}

/// 玻璃的邊：上面很淡、下緣比較亮（光從下面透上來的感覺）
class _RimPaint extends CustomPainter {
  final double r, a;
  _RimPaint(this.r, this.a);
  @override
  void paint(Canvas c, Size s) {
    final rr = RRect.fromRectAndRadius((Offset.zero & s).deflate(.5), Radius.circular(math.max(0, math.min(r, math.min(s.width, s.height) / 2) - .5)));
    c.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: .10 * a), Colors.white.withValues(alpha: .06 * a), Colors.white.withValues(alpha: .42 * a)],
          stops: const [0, .5, 1],
        ).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(_RimPaint o) => o.r != r || o.a != a;
}
