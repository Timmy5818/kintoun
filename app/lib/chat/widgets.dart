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

/// 思考中的轉圈（仿 Siri）：8 顆發光的點排成一圈慢慢轉，每轉一陣子就散開、攪成一團，再收回成一圈。
/// 一個循環 [_dotsLoop]；t 是循環裡的位置（0～1），所有動作都是 t 的整數倍頻率，接回 0 時不會跳
const _dotsLoop = Duration(milliseconds: 4400);

class _Dots extends StatefulWidget {
  final Color color;
  const _Dots({required this.color});
  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: _dotsLoop)..repeat();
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
