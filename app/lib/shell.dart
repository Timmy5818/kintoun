// 設定視窗的骨架：左邊浮起的側欄、上面的工具列、中間的內容，以及蓋在上面的小視窗。
import 'dart:io';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'bridge.dart';
import 'glass.dart';
import 'glass_menu.dart';
import 'children.dart';
import 'i18n.dart';
import 'menu.dart';
import 'model.dart';
import 'pages.dart';
import 'settings_chat.dart';
import 'ui.dart';
import 'win.dart';
import 'win_frame.dart';

/// 小視窗的種類與大小（跟原本的獨立視窗一樣大）
const childSpec = {
  'lines': ('台詞', Size(860, 660)),
  'import': ('匯入角色', Size(680, 720)),
  'transfer': ('匯出與匯入', Size(640, 640)),
  'when': ('顯示時機', Size(880, 700)),
};

class ShellState {
  String tab = 'misc', cur = 'all', sure = '', ask = '', upd = '';
  /// 目前在哪一區：''＝首頁（選聊天或桌面寵物）、'chat'、'pet'。只裝一種時直接進那一區
  String area = '';
  int mon = 0;
  double px = 1, py = 1;
  bool hold = false;
  List packRes = [];
  bool updBusy = false, updGo = false;
  bool uninstalling = false;
  String uninstallErr = '';
  final body = ScrollController();

  // 小視窗
  String? child;
  String arg = '';
  bool busy = false, hover = false;
  Map<String, dynamic>? result;

  void begin(String start) {
    mon = (model.st['screen'] as num?)?.toInt() ?? 0;
    px = (model.st['x'] as num?)?.toDouble() ?? 1;
    py = (model.st['y'] as num?)?.toDouble() ?? 1;
    final i = start.indexOf(':');
    if (i > 0 && childSpec.containsKey(start.substring(0, i))) open(start.substring(0, i), start.substring(i + 1));
    if (Side.nav.any((n) => n.$1 == start)) go(start); // 直接打開某一頁（截圖、測試用）
  }

  /// 進入某一區（從首頁的卡片、聊天視窗的「設定…」、悟空選單）
  /// 首頁點了沒裝的那一塊：反白並提示要安裝
  String missing = '';

  /// 跳到某一區（聊天視窗的「設定…」、悟空選單）：'' 一般、'chat' 聊天的第一頁、'pet' 桌面寵物的第一頁。
  /// 全部設定都在同一條側欄裡，沒裝的那一區會反白
  void goArea(String a, {bool first = false}) {
    missing = '';
    area = '';
    final to = switch (a) { 'chat' => 'c_sources', 'pet' => hasPet ? 'who' : 'p_get', _ => 'misc' };
    needPet = Side.petOff(to) ? to : null;
    tab = needPet == null ? to : 'misc';
    sure = ask = '';
    if (body.hasClients) body.jumpTo(0);
    model.changed();
  }

  /// 桌面寵物關著時點了它的頁面：跳提示，記住要去哪一頁
  String? needPet;

  void go(String k) {
    if (Side.missingFor(k) == '桌面寵物') k = 'p_get'; // 沒裝桌面寵物：它的頁面都換成「安裝桌面寵物」
    needPet = Side.petOff(k) ? k : null;
    if (needPet != null) return model.changed();
    tab = k;
    // 聊天的設定可能在聊天視窗那邊被改過：每次打開都重新讀
    if (k.startsWith('c_') || k == 'ai') chatPrefs.loaded = false;
    sure = ask = '';
    if (body.hasClients) body.jumpTo(0);
    model.changed();
  }

  void open(String kind, String a) {
    if (child != null) return;
    child = kind;
    arg = a;
    busy = hover = false;
    result = null;
    Bridge.send({'cmd': 'open', 'kind': kind, 'arg': a});
    Win.lights(false);
    model.changed();
  }

  void close() {
    if (needPet != null) {
      needPet = null;
      return model.changed();
    }
    if (child == null) return;
    model.flush();
    child = null;
    Bridge.send({'cmd': 'close'});
    Win.lights(true);
    model.changed();
  }

  void onStatus(dynamic s) {
    model.status(s);
    if (!hold) {
      px = (s['x'] as num).toDouble();
      py = (s['y'] as num).toDouble();
    }
    model.changed();
  }

  void onResult(dynamic o) {
    if (child != null) {
      result = Map<String, dynamic>.from(o);
    } else {
      packRes = o['lines'];
    }
    model.changed();
  }

  void onBusy(bool b) {
    busy = b;
    if (b) result = {'ok': true, 'lines': [], 'checking': true};
    model.changed();
  }

  /// 解除安裝沒有完成：按了取消（空字串）或失敗的原因。成功的話程式會直接結束
  void onUninstall(String e) {
    uninstalling = false;
    uninstallErr = e;
    model.changed();
  }

  void onUpdate(dynamic r) {
    upd = r['error'] == true ? '連不上 GitHub，等一下再試' : r['latest'] != null ? '有新版本 ${r['latest']}' : '已經是最新版本';
    updGo = r['latest'] != null;
    updBusy = false;
    model.changed();
  }
}

final shell = ShellState();

class Shell extends StatelessWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: model, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final s = shell;
    if (Side.petOff(s.tab)) s.tab = 'misc'; // 正在看桌面寵物的頁面時從選單把它關掉
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): s.close},
      child: Focus(
        autofocus: true,
        child: Material(
          color: p.pane,
          child: DefaultTextStyle(
            style: body,
            child: Stack(children: [
              // 工具列橫跨整個視窗，側欄浮在它上面
              Positioned(left: 0, right: 0, top: 0, child: Bar()),
              Positioned(
                left: 224,
                right: 0,
                top: barHeight,
                bottom: 0,
                child: Scroll(
                  controller: s.body,
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 34),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      // 換頁時淡入、稍微往上滑
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey('${shell.area}/${shell.tab}'),
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                        builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 8), child: child)),
                        child: page(),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(left: 8, top: 8, bottom: 8, width: 216, child: Side()),
              // Windows：右上角自己畫的最小化、最大化、關閉（系統的標題列拿掉了）
              if (Platform.isWindows) Positioned(top: 0, right: 0, child: WinCaption(dark: p.dark)),
              if (s.child != null) ...[
                Positioned.fill(child: GestureDetector(onTap: () {}, child: Container(color: p.dark ? const Color(0x6b000000) : const Color(0x29000000)))),
                Positioned.fill(child: Center(child: ChildFrame(kind: s.child!))),
              ],
              if (s.needPet case final to?) ...[
                Positioned.fill(child: GestureDetector(onTap: s.close, child: Container(color: p.dark ? const Color(0x6b000000) : const Color(0x29000000)))),
                Positioned.fill(child: Center(child: _NeedPet(to))),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

double get barHeight => hasPet && (shell.tab == 'who' || (shell.tab == 'look' && (model.init['screens'] as List).isNotEmpty)) ? 96 : 52;

/// 左邊浮起來的側欄
class Side extends StatelessWidget {
  const Side({super.key});
  /// 全部設定在同一條側欄：最上面是兩邊共用的「一般」，接著聊天、桌面寵物兩區，最後是關於。
  /// 代號以 # 開頭的是分區標題
  static const chatNav = [
    ('c_sources', 'AI 來源', 'source'),
    ('c_model', '模型與權限', 'model'),
    ('c_quick', '快速提問', 'quick'),
    ('c_keys', '快捷鍵與語音', 'keys'),
    ('c_general', '聊天備份', 'save'),
  ];
  static const petNav = [('ai', 'AI 連動', 'ai'), ('who', '人物與狀態', 'who'), ('look', '外觀與位置', 'look'), ('c_pet', '聊天寵物', 'pet')];
  /// 沒裝桌面寵物：它的設定（含聊天視窗角落的人物）全部不出現，只留一個「安裝桌面寵物」（到 GitHub 下載）
  static List<(String, String, String)> get nav => [
        ('misc', '一般', 'misc'),
        ('c_look', '外觀', 'look'), // 顏色是全部視窗共用的，所以跟「一般」放一起
        ('#chat', '聊天', ''),
        ...chatNav,
        ('#pet', '桌面寵物', ''),
        if (hasPet) ...petNav else ('p_get', '安裝桌面寵物', 'pet'),
        ('#', '', ''),
        ('about', '關於', 'about'),
      ];

  /// 這一頁屬於哪個沒裝的部分（沒裝聊天＝'聊天'，沒裝桌面寵物＝'桌面寵物'，都有裝＝null）
  static String? missingFor(String k) {
    if (petNav.any((n) => n.$1 == k) && !hasPet) return '桌面寵物';
    if (k.startsWith('c_') && k != 'c_look' && !hasChat) return '聊天';
    return null;
  }

  /// 有裝桌面寵物，但在「一般」關掉了：它的頁面不能用
  static bool petOff(String k) => hasPet && model.c['pet'] == false && petNav.any((n) => n.$1 == k);

  @override
  Widget build(BuildContext context) => GestureDetector(
        onPanStart: (_) => Win.drag(),
        // 浮起來的玻璃側欄
        child: Glass(
          dark: p.dark,
          radius: 16,
          tint: p.side.withValues(alpha: .85),
          padding: EdgeInsets.fromLTRB(10, isMac ? 52 : 14, 10, 12),
          child: Column(children: [
            Expanded(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: ListView(padding: EdgeInsets.zero, children: [
                  for (final (k, n, i) in nav)
                    if (k == '#')
                      Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 10), child: Container(height: 1, color: p.dark ? const Color(0x1fffffff) : const Color(0x14000000)))
                    else if (k.startsWith('#'))
                      // 分區標題：小小的灰字，跟系統設定一樣
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 8, 6),
                        child: Opacity(
                          opacity: (k == '#pet' || Side.missingFor('c_sources') == null) && !(k == '#pet' && Side.petOff('who')) ? 1 : .45,
                          child: t(n, style: dimS.copyWith(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      )
                    else
                      NavItem(k, n, icon: i),
                ]),
              ),
            ),
            Container(height: 1, color: p.dark ? const Color(0x1fffffff) : const Color(0x14000000)),
            const SizedBox(height: 11),
            HoverBox(
              onTap: () {
                shell.go('misc');
                WidgetsBinding.instance.addPostFrameCallback((_) => shell.body.animateTo(260, duration: const Duration(milliseconds: 200), curve: Curves.easeOut));
              },
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ico('globe', 15, p.blue),
                const SizedBox(width: 6),
                Text(langNames.firstWhere((e) => e.$1 == lang, orElse: () => langNames.first).$2, style: body),
              ]),
            ),
          ]),
        ),
      );
}

/// 「要先開啟桌面寵物」的提示
class _NeedPet extends StatelessWidget {
  final String to;
  const _NeedPet(this.to);
  @override
  Widget build(BuildContext context) => Container(
        width: 340,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: p.pane,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.edge),
          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 30, offset: Offset(0, 10))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          t('要先開啟桌面寵物', style: boldS.copyWith(fontSize: 15)),
          const SizedBox(height: 6),
          t('桌面寵物現在是關閉的，開啟後才能使用這些設定。', style: body),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            Btn('取消', shell.close),
            const SizedBox(width: 8),
            Btn('開啟桌面寵物', () {
              model.c['pet'] = true;
              model.save();
              shell.go(to);
            }, kind: BtnKind.main),
          ]),
        ]),
      );
}

class NavItem extends StatefulWidget {
  final String k, n;
  final String? icon;
  const NavItem(this.k, this.n, {super.key, this.icon});
  @override
  State<NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<NavItem> {
  bool hover = false;
  @override
  Widget build(BuildContext context) {
    final k = widget.k;
    final on = shell.tab == k;
    final row = Row(children: [
      ico(widget.icon ?? k, 20, p.blue),
      const SizedBox(width: 13),
      Expanded(child: t(widget.n, style: body.copyWith(fontSize: 14), lines: 1)),
    ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      // 沒裝聊天、或桌面寵物關著：那些頁面反灰
      child: Opacity(
        opacity: Side.missingFor(k) != null || Side.petOff(k) ? .4 : 1,
        child: MouseRegion(
          onEnter: (_) => setState(() => hover = true),
          onExit: (_) => setState(() => hover = false),
          child: Tap(
            onTap: () => shell.go(k),
            child: on
                ? Glass(
                    dark: p.dark,
                    height: 36,
                    radius: 10,
                    // 跟 BetterDisplay 一樣：選到的是明顯的灰底
                    tint: p.dark ? const Color(0x47ffffff) : const Color(0x29000000),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: row,
                  )
                : AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: hover ? p.ink.withValues(alpha: .06) : null, borderRadius: BorderRadius.circular(10)),
                    child: row,
                  ),
          ),
        ),
      ),
    );
  }
}

/// 滑鼠移上去有底色的小按鈕
class HoverBox extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final double height;
  final EdgeInsets pad;
  const HoverBox({super.key, required this.child, required this.onTap, this.height = 28, this.pad = const EdgeInsets.symmetric(horizontal: 10)});
  @override
  State<HoverBox> createState() => _HoverBoxState();
}

class _HoverBoxState extends State<HoverBox> {
  bool on = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => on = true),
        onExit: (_) => setState(() => on = false),
        child: Tap(
          onTap: widget.onTap,
          child: Container(
            height: widget.height,
            padding: widget.pad,
            decoration: BoxDecoration(color: on ? p.sel : null, borderRadius: BorderRadius.circular(7)),
            child: widget.child,
          ),
        ),
      );
}

/// 上面的工具列：標題，或狀態／螢幕的圓形按鈕。放不下的收進「»」
class Bar extends StatelessWidget {
  const Bar({super.key});

  Widget tabBtn(bool on, Widget icon, String label, VoidCallback tap, {double w = 78}) => Tap(
        onTap: tap,
        child: SizedBox(
          width: w,
          height: 84,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
            Column(children: [
              const SizedBox(height: 6),
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? Color.alphaBlend(p.blue.withValues(alpha: .24), p.pane) : p.circle,
                  border: on ? Border.all(color: p.blue, width: 2) : null,
                ),
                child: icon,
              ),
              const SizedBox(height: 5),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: body.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: on ? p.ink : p.dim)),
            ]),
            if (on) Positioned(bottom: -6, child: CustomPaint(size: const Size(16, 8), painter: _Notch(p.pane))),
          ]),
        ),
      );

  /// 「»」：用系統的選單挑，數量再多也不會擠出邊界
  Widget more<T>(List<T> rest, String Function(T) name, ValueChanged<T> pick) => Builder(
        builder: (ctx) => Tap(
          onTap: () async {
            final v = await showGlassMenu<T>(
              context: ctx,
              anchor: anchorOf(ctx),
              dark: p.dark,
              items: [for (final k in rest) GlassMenuItem<T>(k, name(k))],
            );
            if (v != null) pick(v);
          },
          child: SizedBox(
            width: 78,
            height: 84,
            child: Column(children: [
              const SizedBox(height: 6),
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                padding: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(shape: BoxShape.circle, color: p.circle),
                child: Text('»', style: body.copyWith(fontSize: 25, height: 1, color: p.dim)),
              ),
              const SizedBox(height: 5),
              t('其他 ${rest.length} 個', style: body.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: p.dim)),
            ]),
          ),
        ),
      );

  (List<T>, List<T>) fit<T>(List<T> list, T now, double room, double w, int fixed) {
    final n = ((room + 4) / (w + 4)).floor() - fixed;
    if (list.length <= n) return (list, []);
    final k = n < 2 ? 1 : n - 1;
    final show = list.sublist(0, k);
    if (list.indexOf(now) >= k) show[k - 1] = now;
    return (show, list.where((x) => !show.contains(x)).toList());
  }

  @override
  Widget build(BuildContext context) {
    final s = shell;
    final screens = model.init['screens'] as List;
    return GestureDetector(
      onPanStart: (_) => Win.drag(),
      onDoubleTap: Platform.isWindows ? Win.toggleMax : null,
      child: Container(
        height: barHeight,
        padding: EdgeInsets.fromLTRB(252, 6, Platform.isWindows ? 150 : 20, 6),
        decoration: BoxDecoration(color: p.bar, border: Border(bottom: BorderSide(color: p.edge))),
        child: LayoutBuilder(builder: (context, box) {
          final room = box.maxWidth;
          Widget row(List<Widget> k) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < k.length; i++) ...[if (i > 0) const SizedBox(width: 4), k[i]],
              ]);
          if (hasPet && s.tab == 'who') {
            final keys = model.states.map((x) => x['key'] as String).toList();
            final (show, rest) = fit(keys, s.cur, room, 78, 2);
            return row([
              tabBtn(s.cur == 'all', ico('all', 24, s.cur == 'all' ? p.ink : p.dim), tr('總覽'), () => pickState('all')),
              for (final k in show)
                tabBtn(k == s.cur, ico(icons.containsKey(k) ? k : 'star', 24, k == s.cur ? p.ink : p.dim), model.nm(k), () => pickState(k)),
              if (rest.isNotEmpty) more<String>(rest, model.nm, pickState),
              tabBtn(false, ico('plus', 24, p.dim), tr('新增'), addState),
            ]);
          }
          if (hasPet && s.tab == 'look' && screens.isNotEmpty) {
            final idx = List.generate(screens.length, (i) => i);
            final (show, rest) = fit(idx, s.mon, room, 112, 0);
            String sn(int i) => tr(screens[i]['name'] as String);
            return row([
              for (final i in show) tabBtn(i == s.mon, ico('look', 24, i == s.mon ? p.ink : p.dim), sn(i), () => pickScreen(i), w: 112),
              if (rest.isNotEmpty) more<int>(rest, sn, pickScreen),
            ]);
          }
          final title = Side.nav.firstWhere((n) => n.$1 == s.tab, orElse: () => ('', '設定', '')).$2;
          return Center(child: t(title, style: body.copyWith(fontSize: 15, fontWeight: FontWeight.w600)));
        }),
      ),
    );
  }
}

class _Notch extends CustomPainter {
  final Color c;
  _Notch(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()
      ..moveTo(0, s.height)
      ..lineTo(s.width / 2, 0)
      ..lineTo(s.width, s.height)
      ..close();
    canvas.drawPath(path, Paint()..color = c);
  }

  @override
  bool shouldRepaint(_Notch o) => o.c != c;
}

void pickState(String k) {
  shell.cur = k;
  shell.sure = '';
  if (shell.body.hasClients) shell.body.jumpTo(0);
  model.changed();
}

void pickScreen(int i) {
  shell.mon = i;
  Bridge.forget((p) => p.startsWith('wallpaper/'));
  model.changed();
}

void addState() {
  var i = 1;
  while (model.states.any((s) => s['name'] == '自訂 $i')) {
    i++;
  }
  String k;
  do {
    k = 'own-${DateTime.now().microsecondsSinceEpoch.toRadixString(36).substring(4)}';
  } while (model.state(k) != null);
  model.states.add({'key': k, 'name': tr('自訂 $i'), 'character': 'goku', 'when': [], 'apps': [], 'times': [], 'lines': []});
  shell.tab = 'who';
  shell.cur = k;
  model.save();
}

/// 小視窗：蓋在設定視窗上面，後面不能操作。外框跟原本的獨立視窗一樣。
class ChildFrame extends StatelessWidget {
  final String kind;
  const ChildFrame({super.key, required this.kind});
  @override
  Widget build(BuildContext context) {
    final (title, size) = childSpec[kind]!;
    final room = MediaQuery.sizeOf(context);
    final w = clampD(size.width, 300, room.width - 32), h = clampD(size.height, 300, room.height - 32);
    final content = switch (kind) {
      'lines' => LinesWin(),
      'when' => WhenWin(),
      'import' => ImportWin(),
      _ => TransferWin(),
    };
    final takesFiles = kind == 'import' || kind == 'transfer';
    Widget box = Container(
      width: w,
      height: h,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.pane,
        borderRadius: BorderRadius.circular(isMac ? 14 : 8),
        border: Border.all(color: p.dark ? const Color(0xff4a4b52) : const Color(0x33000000), width: .5),
        boxShadow: const [BoxShadow(color: Color(0x47000000), blurRadius: 40, offset: Offset(0, 16))],
      ),
      // 關閉鈕：macOS 是左上角的紅黃綠，Windows 是標題列右邊的 ✕
      child: isMac
          ? Stack(children: [
              Positioned.fill(child: DefaultTextStyle(style: body, child: content)),
              Positioned(left: 20, top: 20, child: Lights(onClose: shell.close)),
            ])
          : Column(children: [
              Container(
                height: 32,
                color: p.dark ? const Color(0xff202020) : const Color(0xfff3f3f3),
                child: Row(children: [
                  const SizedBox(width: 12),
                  Expanded(child: t(title, style: body.copyWith(fontSize: 12))),
                  WinClose(onClose: shell.close),
                ]),
              ),
              Expanded(child: DefaultTextStyle(style: body, child: content)),
            ]),
    );
    if (takesFiles) {
      box = DropTarget(
        onDragEntered: (_) {
          shell.hover = true;
          model.changed();
        },
        onDragExited: (_) {
          shell.hover = false;
          model.changed();
        },
        onDragDone: (d) {
          shell.hover = false;
          model.changed();
          if (d.files.isNotEmpty && !shell.busy) Bridge.send({'cmd': 'import', 'path': d.files.first.path});
        },
        child: box,
      );
    }
    return Semantics(label: tr(title), child: box);
  }
}

/// macOS 視窗左上角的紅黃綠按鈕（小視窗只能關閉）
class Lights extends StatefulWidget {
  final VoidCallback onClose;
  const Lights({super.key, required this.onClose});
  @override
  State<Lights> createState() => _LightsState();
}

class _LightsState extends State<Lights> {
  bool over = false;
  @override
  Widget build(BuildContext context) {
    Widget dot(Color c, {bool close = false}) => Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.only(right: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: const Color(0x1f000000), width: .5)),
          child: close && over ? const Icon(Icons.close, size: 9, color: Color(0xff4d0000)) : null,
        );
    return MouseRegion(
      onEnter: (_) => setState(() => over = true),
      onExit: (_) => setState(() => over = false),
      child: Row(children: [
        Tap(onTap: widget.onClose, child: dot(const Color(0xffff5f57), close: true)),
        dot(p.dark ? const Color(0xff4a4b52) : const Color(0xffd6d6d9)),
        dot(p.dark ? const Color(0xff4a4b52) : const Color(0xffd6d6d9)),
      ]),
    );
  }
}

class WinClose extends StatefulWidget {
  final VoidCallback onClose;
  const WinClose({super.key, required this.onClose});
  @override
  State<WinClose> createState() => _WinCloseState();
}

class _WinCloseState extends State<WinClose> {
  bool over = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => over = true),
        onExit: (_) => setState(() => over = false),
        child: Tap(
          onTap: widget.onClose,
          child: Container(
            width: 46,
            height: 32,
            color: over ? const Color(0xffc42b1c) : Colors.transparent,
            alignment: Alignment.center,
            child: Icon(Icons.close, size: 16, color: over ? Colors.white : p.ink),
          ),
        ),
      );
}

// ───────────────────────── 上方選單列（macOS） ─────────────────────────

String _menuKey = '';

/// 設定視窗的選單：依語言、目前在哪一區、哪一頁組好交給系統
void settingsMenu() {
  if (!Platform.isMacOS || !model.ready) return;
  final nav = Side.nav;
  final key = '$lang|${shell.area}|${shell.tab}|${model.c['scale']}|$hasChat|$hasPet';
  if (key == _menuKey) return;
  _menuKey = key;
  final scale = (model.c['scale'] as num? ?? 100).toInt();
  Win.menu([
    appMenu(quitTitle: '關閉設定', settings: false),
    editMenu([]),
    {
      'title': tr('顯示'),
      'items': [
        mi('zoomIn', '放大', key: '+', enabled: scale < 200),
        mi('zoomOut', '縮小', key: '-', enabled: scale > 75),
        mi('zoomReset', '實際大小', key: '0', enabled: scale != 100),
      ],
    },
    {
      'title': tr('前往'),
      'items': [
        for (final (i, (k, n, _)) in [for (final x in nav) if (!x.$1.startsWith('#')) x].indexed)
          mi('tab:$k', n, key: i < 9 ? '${i + 1}' : '', on: shell.tab == k),
      ],
    },
    windowMenu(),
    helpMenu(),
  ]);
}

void settingsMenuAction(String id) {
  if (id.startsWith('area:')) return shell.goArea(id.substring(5));
  if (id.startsWith('tab:')) return shell.go(id.substring(4));
  switch (id) {
    case 'quitAll':
      Bridge.send({'cmd': 'quit_all'});
    case 'help':
      Bridge.send({'cmd': 'link', 'to': 'repo'});
    case 'issue':
      Bridge.send({'cmd': 'link', 'to': 'issues'});
    case 'releases':
      Bridge.send({'cmd': 'link', 'to': 'release'});
    case 'zoomIn' || 'zoomOut' || 'zoomReset':
      final s = (model.c['scale'] as num? ?? 100).toInt();
      model.c['scale'] = id == 'zoomReset' ? 100 : (s + (id == 'zoomIn' ? 10 : -10)).clamp(75, 200);
      model.save();
      Win.fit();
  }
}
