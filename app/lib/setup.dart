// Windows 安裝檔的畫面（KINTOUN_UI=setup）：選功能 → 安裝中 → 完成。
// 安裝檔（packaging/windows.nsi）先把這個畫面解開到暫存資料夾再打開它；圖片和文字在 packaging/setup，不會裝進電腦。
// 真正的安裝＝用 /S 再執行一次同一個安裝檔，跟大量安裝走同一條路。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'chat.dart' show chatShots;
import 'i18n.dart' as i18n;
import 'ui.dart' show baseFont, fonts;
import 'win_frame.dart';

const _ink = Color(0xff1b1a3a), _mute = Color(0xff5b5a75), _line = Color(0xffd9d8e6), _blue = Color(0xff3a4fd0), _foot = Color(0xfff3f3f7), _night = Color(0xff16143f);

final _key = GlobalKey();

/// 每種語言的截圖合成一張，這是各張的位置（跟 packaging/setup/pic-*.webp 一起改）
const shots = {
  'chat': Rect.fromLTWH(0, 0, 1120, 771),
  'look': Rect.fromLTWH(0, 771, 980, 731),
  'quick': Rect.fromLTWH(980, 771, 720, 447),
  'pet': Rect.fromLTWH(720, 1502, 660, 752),
};

Future<void> startSetup() async {
  final env = Platform.environment, dir = env['KINTOUN_SETUP'] ?? '.';
  final all = jsonDecode(await File('$dir/texts.json').readAsString()) as Map;
  final l = all.containsKey(env['KINTOUN_SETUP_LANG']) ? env['KINTOUN_SETUP_LANG']! : 'en';
  i18n.lang = l;
  final target = env['KINTOUN_SETUP_DIR'] ?? '';
  bool has(String c) => File('$target\\components\\$c').existsSync();
  final again = has('chat') || has('pet'); // 裝過了：照現在裝的打勾
  final t = Map<String, String>.from(all[l] as Map);
  final pic = await decodeImageFromList(await File('$dir/pic-$l.webp').readAsBytes());
  winFrameInit();
  // 開發用：KINTOUN_SETUP_SHOT=資料夾 時把畫面存成圖（實機測試用）
  chatShots(env: 'KINTOUN_SETUP_SHOT', prefix: 'u', key: _key);
  runApp(RepaintBoundary(key: _key, child: SetupApp(t: t, dir: dir, target: target, pic: pic, chat: !again || has('chat'), pet: !again || has('pet'), run: _run)));
  await const MethodChannel('goku/win').invokeMethod('setup', {'title': t['title'], 'w': 820.0, 'h': 562.0, 'minW': 820.0, 'minH': 562.0, 'fixed': 1.0});
}

/// 裝好了沒；`seen` 回報 0～1 的進度
Future<bool> _run(String to, bool chat, bool pet, void Function(double) seen) async {
  final env = {...Platform.environment, 'KINTOUN_SETUP_DIR': to};
  int size() {
    var n = 0;
    try {
      n += File('$to\\kumohane.exe').lengthSync();
      n += Directory('$to\\settings').listSync(recursive: true).whereType<File>().fold(0, (n, f) => n + f.lengthSync());
    } catch (_) {} // 還沒有，或正在換檔案
    return n;
  }

  final want = (int.tryParse(env['KINTOUN_SETUP_KB'] ?? '') ?? 0) * 1024;
  // 更新時舊檔案還在，等它被清掉才開始算
  final old = size();
  var fresh = old == 0;
  final timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
    final n = size();
    if (n < old) fresh = true;
    seen(fresh && want > 0 ? (n / want).clamp(0, .99) : 0);
  });
  try {
    final r = await Process.run(env['KINTOUN_SETUP_EXE'] ?? '', ['/S', '/CHAT=${chat ? 1 : 0}', '/PET=${pet ? 1 : 0}', '/UILANG=${i18n.lang}'], environment: env);
    return r.exitCode == 0 && File('$to\\kumohane.exe').existsSync();
  } catch (_) {
    return false;
  } finally {
    timer.cancel();
  }
}

class SetupApp extends StatefulWidget {
  final Map<String, String> t;
  final String dir, target;
  final ui.Image pic;
  final bool chat, pet;
  final int step;
  final Future<bool> Function(String to, bool chat, bool pet, void Function(double)) run;
  const SetupApp({super.key, required this.t, required this.dir, required this.target, required this.pic, required this.run, this.chat = true, this.pet = true, this.step = 0});
  @override
  State<SetupApp> createState() => _SetupAppState();
}

class _SetupAppState extends State<SetupApp> {
  late bool chat = widget.chat, pet = widget.pet;
  late int step = widget.step; // 0 選功能、1 安裝中、2 完成
  late String to = widget.target;
  bool open = true, failed = false;
  double done = 0;
  int slide = 0;
  Timer? slides;

  Map<String, String> get t => widget.t;

  @override
  void dispose() {
    slides?.cancel();
    super.dispose();
  }

  Future<void> _install() async {
    setState(() {
      step = 1;
      done = 0;
      failed = false;
    });
    slides = Timer.periodic(const Duration(seconds: 3), (_) => setState(() => slide = (slide + 1) % 3));
    final ok = await widget.run(to, chat, pet, (v) {
      if (mounted && step == 1) setState(() => done = math.max(done, v));
    });
    slides?.cancel();
    if (!mounted) return;
    setState(() {
      failed = !ok;
      step = ok ? 2 : 0;
    });
  }

  Future<void> _pick() async {
    final d = await getDirectoryPath(initialDirectory: Directory(to).parent.existsSync() ? Directory(to).parent.path : null);
    // 裝在自己的資料夾裡，解除安裝才不會碰到別的檔案
    if (d != null && mounted) setState(() => to = d.toLowerCase().endsWith('kumohaneai') ? d : '${d.endsWith('\\') ? d.substring(0, d.length - 1) : d}\\KumohaneAI');
  }

  Future<void> _finish() async {
    if (open) {
      // 不能把安裝畫面自己的設定帶給程式
      final env = {for (final e in Platform.environment.entries) if (!e.key.toUpperCase().startsWith('KINTOUN_')) e.key: e.value};
      await Process.start('$to\\kumohane.exe', const [], workingDirectory: to, environment: env, includeParentEnvironment: false, mode: ProcessStartMode.detached);
    }
    _close();
  }

  void _close() => const MethodChannel('goku/win').invokeMethod('close');

  TextStyle _s(double size, {Color c = _ink, FontWeight w = FontWeight.w400, double h = 1.4}) => TextStyle(fontSize: size, color: c, fontWeight: w, height: h);

  Widget _img(String f, {BoxFit fit = BoxFit.cover}) => Image.file(File('${widget.dir}/$f'), fit: fit, gaplessPlayback: true);

  Widget _shot(String k, double w, {double r = 0}) => ClipRRect(
        borderRadius: BorderRadius.circular(r),
        child: CustomPaint(size: Size(w, shots[k]!.height * w / shots[k]!.width), painter: _Shot(widget.pic, shots[k]!)),
      );

  ButtonStyle _bs(bool main) => ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) => !main ? Colors.white : s.contains(WidgetState.disabled) ? _blue.withValues(alpha: .4) : _blue),
        foregroundColor: WidgetStatePropertyAll(main ? Colors.white : _ink),
        side: WidgetStatePropertyAll(BorderSide(color: main ? Colors.transparent : const Color(0xffb9b8cc))),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
        minimumSize: const WidgetStatePropertyAll(Size(104, 36)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 20)),
        textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 14, height: 1.2, fontFamily: baseFont, fontFamilyFallback: fonts)),
      );

  Widget _btn(String k, VoidCallback? on, {bool main = false}) => TextButton(style: _bs(main), autofocus: main, onPressed: on, child: Text(t[k]!));

  Widget _link(String k, VoidCallback on) => TextButton(
        style: TextButton.styleFrom(foregroundColor: _blue, minimumSize: const Size(0, 30), padding: const EdgeInsets.symmetric(horizontal: 6), textStyle: TextStyle(fontSize: 13, fontFamily: baseFont, fontFamilyFallback: fonts)),
        onPressed: on,
        child: Text(t[k]!),
      );

  Widget _check(bool v, VoidCallback flip) => SizedBox(
        width: 20,
        height: 20,
        child: Checkbox(value: v, activeColor: _blue, side: const BorderSide(color: Color(0xff8f8ea8), width: 1.5), onChanged: (_) => flip()),
      );

  Widget _foota(List<Widget> c) => Container(
        height: 64,
        color: _foot,
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Row(children: c),
      );

  Widget _card(String k, bool on, VoidCallback flip) => Expanded(
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: flip,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? _blue : _line, width: 2)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: AnimatedOpacity(
                    opacity: on ? 1 : .35,
                    duration: const Duration(milliseconds: 150),
                    // 圖不跟著文字方向左右翻
                    child: Stack(clipBehavior: Clip.hardEdge, textDirection: TextDirection.ltr, fit: StackFit.expand, children: [
                      _img(k == 'chat' ? 'night.jpg' : 'day.jpg'),
                      if (k == 'chat') Positioned(left: 28, top: 24, child: _shot('chat', 480, r: 8)) else Positioned(left: 87, top: 5, child: _shot('pet', 190)),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _check(on, flip),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t[k]!, style: _s(16, w: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(t['${k}d']!, style: _s(13, c: _mute, h: 1.5)),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _choose() => Column(children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 18, 32, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                SizedBox(width: 56, height: 56, child: _img('icon.png')),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t['q']!, style: _s(24, w: FontWeight.w600, h: 1.25)),
                    const SizedBox(height: 2),
                    Text(t['sub']!, style: _s(14, c: _mute)),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _card('chat', chat, () => setState(() => chat = !chat)),
                  const SizedBox(width: 20),
                  _card('pet', pet, () => setState(() => pet = !pet)),
                ]),
              ),
              const SizedBox(height: 10),
              if (failed)
                Text(t['fail']!, style: _s(13, c: const Color(0xffb3261e)))
              else
                Row(children: [
                  Text(t['loc']!, style: _s(13, c: _mute)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(to, textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: _s(13))),
                  _link('change', _pick),
                ]),
            ]),
          ),
        ),
        _foota([
          _link('lic', () => Process.start('notepad.exe', ['${widget.dir}\\LICENSE.txt'], mode: ProcessStartMode.detached)),
          const SizedBox(width: 12),
          Expanded(child: Text(chat || pet ? '' : t['need']!, textAlign: TextAlign.end, style: _s(13, c: const Color(0xffb3261e)))),
          const SizedBox(width: 12),
          if (failed) ...[_btn('change', _pick), const SizedBox(width: 12)],
          _btn('cancel', _close),
          const SizedBox(width: 12),
          _btn('install', chat || pet ? _install : null, main: true),
        ]),
      ]);

  Widget _installing() {
    final s = const ['chat', 'look', 'quick'][slide], n = slide + 1;
    return Column(children: [
      Expanded(
        child: Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
          ColoredBox(color: _night, child: _img('night.jpg')),
          PositionedDirectional(start: 300, top: 40, child: _shot(s, 640, r: 10)),
          PositionedDirectional(
            start: 32,
            top: 100,
            width: 240,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['s$n']!, style: _s(28, c: Colors.white, w: FontWeight.w600, h: 1.25)),
              const SizedBox(height: 10),
              Text(t['s${n}d']!, style: _s(15, c: const Color(0xffd3d2ef), h: 1.6)),
            ]),
          ),
        ]),
      ),
      Container(
        height: 84,
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Row(children: [Expanded(child: Text(t['ing']!, style: _s(14))), if (done > 0) Text('${(done * 100).round()}%', style: _s(14))]),
          const SizedBox(height: 10),
          LinearProgressIndicator(value: done > 0 ? done : null, minHeight: 6, borderRadius: BorderRadius.circular(3), color: _blue, backgroundColor: const Color(0xffe3e2ee)),
        ]),
      ),
    ]);
  }

  Widget _finished() => Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 328,
          child: Stack(fit: StackFit.expand, children: [
            _img('night-side.jpg'),
            Center(child: SizedBox(width: 160, height: 160, child: _img('icon.png'))),
          ]),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(40, 40, 40, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t['done']!, style: _s(32, w: FontWeight.w600, h: 1.2)),
                  const SizedBox(height: 14),
                  Text(t['doned']!, style: _s(15, c: _mute, h: 1.6)),
                  const SizedBox(height: 6),
                  _shot('quick', 400),
                  const SizedBox(height: 6),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => open = !open),
                    child: Row(children: [_check(open, () => setState(() => open = !open)), const SizedBox(width: 10), Expanded(child: Text(t['open']!, style: _s(15)))]),
                  ),
                ]),
              ),
            ),
            _foota([const Spacer(), _btn('finish', _finish, main: true)]),
          ]),
        ),
      ]);

  Widget _bar() => Container(
        height: 32,
        color: _foot,
        child: Stack(fit: StackFit.passthrough, children: [
          Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onPanStart: (_) => const MethodChannel('goku/win').invokeMethod('drag'))),
          Row(textDirection: TextDirection.ltr, children: [
            const SizedBox(width: 14),
            SizedBox(width: 16, height: 16, child: _img('icon.png')),
            const SizedBox(width: 8),
            Expanded(child: IgnorePointer(child: Text(t['title']!, textDirection: i18n.rtl ? TextDirection.rtl : TextDirection.ltr, textAlign: TextAlign.left, style: _s(12)))),
            // 裝到一半不能關
            if (step != 1) const WinCaption(dark: false, closeOnly: true),
          ]),
        ]),
      );

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: t['title']!,
        theme: ThemeData(brightness: Brightness.light, scaffoldBackgroundColor: Colors.transparent, fontFamily: baseFont, fontFamilyFallback: fonts),
        builder: (context, child) => WinRound(line: _line, child: Directionality(textDirection: i18n.rtl ? TextDirection.rtl : TextDirection.ltr, child: child!)),
        home: Material(
          color: Colors.white,
          child: Column(children: [
            _bar(),
            Expanded(child: switch (step) { 0 => _choose(), 1 => _installing(), _ => _finished() }),
          ]),
        ),
      );
}

class _Shot extends CustomPainter {
  final ui.Image pic;
  final Rect from;
  const _Shot(this.pic, this.from);
  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(pic, from, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  @override
  bool shouldRepaint(_Shot old) => old.from != from || old.pic != pic;
}
