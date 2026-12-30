// Windows 的標題列：像新的記事本、檔案總管一樣由 Flutter 自己畫（系統的標題列在 windows/runner 拿掉了）。
// 空白處按住可以拖動視窗、按兩下放到最大；右上角是最小化、最大化（還原）、關閉。
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'i18n.dart';

const _ch = MethodChannel('goku/win');

/// 視窗現在是不是放到最大（右上角的按鈕要換成「還原」）
final winMax = ValueNotifier(false);

/// 放到最大或貼齊螢幕邊（並排）：四個角要是直角
final winSquare = ValueNotifier(false);

/// 視窗是不是在最前面（系統的影子在前面時比較深）
final winActive = ValueNotifier(true);

/// Windows：整個視窗切成大圓角。側欄圓角 16、離視窗邊 8，外圈就要 24，兩個弧度才平行
/// （系統的圓角固定只有 8，角落會多出一塊）。圓角外面是透明的，視窗外框在 windows/runner 設定
class WinRound extends StatelessWidget {
  final Color line;
  final Widget child;
  const WinRound({super.key, required this.line, required this.child});
  @override
  Widget build(BuildContext context) => !Platform.isWindows
      ? child
      : ListenableBuilder(
          listenable: Listenable.merge([winSquare, winActive]),
          child: child,
          builder: (context, child) {
            final square = winSquare.value;
            final r = BorderRadius.circular(square ? 0 : 24);
            final shade = winActive.value ? const [Color(0x09000000), Color(0x21000000)] : const [Color(0x05000000), Color(0x11000000)];
            return Container(
              // 系統的影子是照長方形畫的，圓角外面那一小塊沒有影子；補上差不多深的，看起來才連得起來
              decoration: square ? null : BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: shade)),
              foregroundDecoration: square ? null : BoxDecoration(borderRadius: r, border: Border.all(color: line)),
              child: ClipRRect(borderRadius: r, child: child),
            );
          },
        );
}

/// 程式開始時叫一次（快速提問不用：它沒有標題列，也自己接 goku/win 的呼叫）
void winFrameInit() {
  if (!Platform.isWindows) return;
  _ch.setMethodCallHandler((c) async {
    if (c.method == 'maxState') winMax.value = c.arguments == true;
    if (c.method == 'active') winActive.value = c.arguments == true;
    if (c.method == 'square') winSquare.value = c.arguments == true;
  });
  _ch.invokeMethod('isMax').then((v) => winMax.value = v == true, onError: (_) {});
}

/// 包在標題列外面：沒有按鈕的地方按住拖動視窗、按兩下放大／還原。
/// 拖動的區域放在內容「下面」，按鈕會先接到點擊（不會按一下就變成拖視窗）
class WinDrag extends StatelessWidget {
  final Widget child;
  const WinDrag({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    if (!Platform.isWindows) return child;
    // passthrough：把外面給的高度原樣傳進去，不然裡面的按鈕會縮成自己的高度、貼在最上面
    return Stack(fit: StackFit.passthrough, children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => _ch.invokeMethod('drag'),
          onDoubleTap: () => _ch.invokeMethod('max'),
        ),
      ),
      child,
    ]);
  }
}

/// 右上角的三顆按鈕（Windows 11 的樣子：46 寬，關閉滑過去變紅）
class WinCaption extends StatelessWidget {
  final bool dark;
  final double height;
  final bool closeOnly;
  const WinCaption({super.key, required this.dark, this.height = 32, this.closeOnly = false});
  @override
  Widget build(BuildContext context) {
    if (!Platform.isWindows) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: winMax,
      builder: (context, max, _) => Row(mainAxisSize: MainAxisSize.min, children: [
        _CapBtn('', tr('最小化'), 'min', dark, height),
        if (!closeOnly)
          _CapBtn(max ? '' : '', tr(max ? '還原' : '最大化'), 'max', dark, height),
        _CapBtn('', tr('關閉'), 'close', dark, height, close: true),
      ]),
    );
  }
}

class _CapBtn extends StatefulWidget {
  final String glyph, tip, method;
  final bool dark, close;
  final double height;
  const _CapBtn(this.glyph, this.tip, this.method, this.dark, this.height, {this.close = false});
  @override
  State<_CapBtn> createState() => _CapBtnState();
}

class _CapBtnState extends State<_CapBtn> {
  bool hover = false, down = false;
  @override
  Widget build(BuildContext context) {
    final ink = widget.dark ? Colors.white : Colors.black;
    final bg = !hover
        ? null
        : widget.close
            ? (down ? const Color(0xffc42b1c).withValues(alpha: .85) : const Color(0xffc42b1c))
            : ink.withValues(alpha: down ? .05 : (widget.dark ? .08 : .06));
    return Tooltip(
      message: widget.tip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        onEnter: (_) => setState(() => hover = true),
        onExit: (_) => setState(() => hover = down = false),
        child: GestureDetector(
          onTapDown: (_) => setState(() => down = true),
          onTapCancel: () => setState(() => down = false),
          onTap: () {
            setState(() => down = false);
            _ch.invokeMethod(widget.method);
          },
          child: Container(
            width: 46,
            height: widget.height,
            color: bg,
            alignment: Alignment.center,
            child: Text(
              widget.glyph,
              style: TextStyle(
                fontFamily: 'Segoe Fluent Icons',
                fontFamilyFallback: const ['Segoe MDL2 Assets'],
                fontSize: 10,
                color: hover && widget.close ? Colors.white : ink.withValues(alpha: .9),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
