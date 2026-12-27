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
