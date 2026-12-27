// 人物的台詞泡泡（設定裡的預覽）：跟桌面上的一樣，是快速提問那種深色半透明玻璃，
// 上深下淺、下緣一圈亮邊、外面一圈柔和的影子，下面有指向人物的尾巴。
// 實際桌面上的泡泡由 Rust 畫（src/canvas.rs 的 bubble），兩邊的顏色和比例要一起改。
import 'package:material_ui/material_ui.dart';

/// 玻璃的顏色（跟 canvas.rs 的 GLASS 一樣）
const bubbleGlass = Color(0xff1a1c22);

/// 字色太暗（例如預設的黑字）放在深色玻璃上看不到：換成白字（跟 text.rs 的 dark() 一樣用亮度一半當分界）
Color bubbleInk(Color c) => c.computeLuminance() < .216 ? Colors.white : c;

class SpeechBubble extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const SpeechBubble({super.key, required this.child, this.maxWidth = 340});

  static const _tail = 10.0;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: _tail),
        child: CustomPaint(
          painter: _BubblePaint(),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8), child: child),
          ),
        ),
      );
}

class _BubblePaint extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    const r = 14.0, tail = SpeechBubble._tail;
    final body = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(r));
    final cx = s.width / 2;
    final shape = Path()
      ..addRRect(body)
      ..moveTo(cx - 9, s.height - 1)
      ..quadraticBezierTo(cx - 2, s.height + tail * .55, cx, s.height + tail)
      ..quadraticBezierTo(cx + 2, s.height + tail * .55, cx + 9, s.height - 1)
      ..close();
    // 影子：往下 3、慢慢淡掉
    c.drawPath(shape.shift(const Offset(0, 3)), Paint()
      ..color = Colors.black.withValues(alpha: .30)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5));
    // 玻璃：上面深、下面淺
    c.drawPath(
      shape,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bubbleGlass.withValues(alpha: .86), bubbleGlass.withValues(alpha: .60)],
        ).createShader(Rect.fromLTWH(0, 0, s.width, s.height + tail)),
    );
    // 邊：上面淡、下緣亮
    c.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: .10), Colors.white.withValues(alpha: .42)],
        ).createShader(Rect.fromLTWH(0, 0, s.width, s.height + tail)),
    );
  }

  @override
  bool shouldRepaint(_BubblePaint o) => false;
}
