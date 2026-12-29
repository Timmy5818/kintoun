part of '../chat.dart';

// 小元件：摘要提示、轉圈的點點、圓形玻璃按鈕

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

/// 快速提問剛問完的小膠囊用的（仿 Siri，見 [_DotsPaint]）：一個循環的時間；t 是循環裡的位置（0～1），
/// 所有動作都是 t 的整數倍頻率，接回 0 時不會跳
const _dotsLoop = Duration(milliseconds: 4400);

/// 聊天視窗、側欄、快速提問面板裡的「正在跑」：照 Siri 回答前的轉圈（[_SiriPaint]）。
/// 自己計時、每秒 30 格（跟快速提問一樣）：對話一跑就很久，每秒 60 格會一直佔掉一整顆 CPU 核心；
/// macOS 聊天視窗的動畫計時也會卡住不動。[label]＝旁邊加「思考中…」
class _Dots extends StatefulWidget {
  final Color color;
  final double size;
  final bool label;
  const _Dots({required this.color, this.size = 22, this.label = false});
  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> {
  // 畫面上全部的轉圈圈共用一個計時：各自計時的話格子錯開，整個視窗會多畫好幾倍
  static final _clock = Stopwatch()..start();
  static final _all = <_DotsState>{};
  static Timer? _timer;
  @override
  void initState() {
    super.initState();
    _all.add(this);
    _timer ??= Timer.periodic(const Duration(milliseconds: 33), (_) {
      for (final d in _all) {
        d.setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _all.remove(this);
    if (_all.isEmpty) {
      _timer?.cancel();
      _timer = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sec = _clock.elapsedMicroseconds / 1e6;
    return RepaintBoundary(
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        CustomPaint(size: Size.square(widget.size), painter: _SiriPaint(sec, widget.color)),
        if (widget.label) ...[
          const SizedBox(width: 8),
          Text(tr('思考中…'), style: _s(14, c: widget.color.withValues(alpha: _DotsPaint.textAlpha(sec * 1000 / _dotsLoop.inMilliseconds)))),
        ],
      ]),
    );
  }
}

/// Siri 聊天視窗的轉圈，數字是從實際錄影量的：6 顆點慢慢往前走（一圈 8 秒），
/// 「變大變亮」沿著圈圈跑得比較快（1.2 秒一圈），最大是最小的 1.8 倍。
/// macOS 側欄的 `DotsView` 是同一個算法，改一邊時兩邊一起改
class _SiriPaint extends CustomPainter {
  final double sec;
  final Color color;
  _SiriPaint(this.sec, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const n = 6, tau = 2 * math.pi;
    final u = size.width, peak = sec / 1.2 * tau;
    // 深色佈景是發光；淺色佈景的深色點只留淡淡的，不然會糊成一團灰
    final glow = color.computeLuminance() > .25 ? .5 : .16;
    for (var i = 0; i < n; i++) {
      final a = (sec / 8 + i / n) * tau;
      final k = .5 + .5 * math.cos(a - peak); // 0＝最小、1＝最大
      final p = size.center(Offset.fromDirection(a, u * .36));
      final r = u * (.055 + .043 * k);
      // 光暈用幾層半透明的圓疊出來：用模糊的話每格都要重算，CPU 多一倍以上
      for (var g = 1; g <= 4; g++) {
        canvas.drawCircle(p, r * (1 + g * .38), Paint()..color = color.withValues(alpha: glow * k * .3));
      }
      canvas.drawCircle(p, r, Paint()..color = color.withValues(alpha: .78 + .22 * k));
    }
  }

  @override
  bool shouldRepaint(_SiriPaint o) => o.sec != sec || o.color != color;
}

/// 快速提問小膠囊的「思考中」：8 顆發光的點排成一圈慢慢轉，每轉一陣子就散開、攪成一團，再收回成一圈
class _DotsPaint extends CustomPainter {
  final double t;
  final Color color;
  _DotsPaint(this.t, this.color);

  /// 思考中的字跟著點點一起慢慢變亮變暗（Siri 的字也會這樣閃）
  static double textAlpha(double t) => .62 + .3 * (.5 + .5 * math.sin(t * 2 * math.pi * 2));

  @override
  void paint(Canvas canvas, Size size) {
    const n = 8, tau = 2 * math.pi;
    final c = size.center(Offset.zero);
    final ring = size.width * .34, dot = size.width * .085;
    // 散開的程度：循環後半段平滑地散開再收回（0 = 整齊的一圈）
    final w = t < .45 ? 0.0 : math.pow(math.sin(math.pi * (t - .45) / .55), 2).toDouble();
    final spin = t * tau; // 整個循環轉一圈
    final glow = Paint()
      ..color = color.withValues(alpha: .45)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, dot * .9);
    for (var i = 0; i < n; i++) {
      final a = spin + i / n * tau + w * 1.1 * math.sin(t * tau * 2 + i * 1.7);
      final r = ring * (1 - w * .6 * (.5 + .5 * math.sin(t * tau * 3 + i * 2.3)));
      final drift = Offset(math.sin(t * tau * 2 + i * 0.9), math.cos(t * tau * 3 + i * 1.3)) * (w * ring * .35);
      final p = c + Offset(math.cos(a), math.sin(a)) * r + drift;
      final k = dot * (.85 + .3 * (.5 + .5 * math.sin(t * tau * 4 + i * 1.1)));
      canvas.drawCircle(p, k * 1.6, glow);
      canvas.drawCircle(p, k, Paint()..color = color);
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
