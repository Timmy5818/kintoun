// 半透明的彈出選單（照 macOS 選單的樣子畫）：後面霧化、圓角、細邊、選到的那行藍底白字。
// Windows 的所有選單，以及 macOS 上沒有系統選單可用的地方，都用這個。
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class GlassMenuItem<T> {
  final T? value;
  final String label;
  final bool enabled;
  final bool checked;
  final bool divider;
  final bool danger;
  /// 自己畫的內容（例如顏色格子）；有的話整塊放進去，不當成一般的選項
  final Widget Function(void Function(T) pick)? custom;
  const GlassMenuItem(this.value, this.label, {this.enabled = true, this.checked = false, this.danger = false})
      : divider = false,
        custom = null;
  const GlassMenuItem.divider()
      : value = null,
        label = '',
        enabled = false,
        checked = false,
        danger = false,
        divider = true,
        custom = null;
  const GlassMenuItem.custom(this.custom)
      : value = null,
        label = '',
        enabled = false,
        checked = false,
        danger = false,
        divider = false;
}

/// macOS 用系統原生的選單（設定視窗走 goku/win；聊天視窗、快速提問開始時改成 goku/chat）
MethodChannel? nativeMenuChannel = Platform.isMacOS ? const MethodChannel('goku/win') : null;

/// 在 `anchor`（整個視窗座標的方框）下面打開；下面放不下就往上開。回傳選到的值。
Future<T?> showGlassMenu<T>({
  required BuildContext context,
  required Rect anchor,
  required List<GlassMenuItem<T>> items,
  required bool dark,
  double minWidth = 0,
  double maxHeight = 420,
  bool showChecks = true,
}) async {
  // macOS：交給系統畫（跟原生的下拉選單一樣，打勾的那項對齊按鈕）；有自己畫的內容才用下面的玻璃選單
  final ch = nativeMenuChannel;
  if (ch != null && items.every((i) => i.custom == null)) {
    final r = await ch.invokeMethod<int>('popup', {
      'items': [for (final i in items) i.divider ? '-' : i.label],
      'disabled': [for (final (k, i) in items.indexed) if (!i.divider && !i.enabled) k],
      'danger': [for (final (k, i) in items.indexed) if (i.danger) k],
      'checked': showChecks ? items.indexWhere((i) => i.checked) : -1,
      'x': anchor.left,
      'y': anchor.top,
      'h': anchor.height,
      'w': math.max(minWidth, anchor.width),
    });
    if (r == null || r < 0 || r >= items.length) return null;
    return items[r].value;
  }
  if (!context.mounted) return null;
  return Navigator.of(context).push<T>(_MenuRoute<T>(anchor, items, dark, minWidth, maxHeight, showChecks));
}

class _MenuRoute<T> extends PopupRoute<T> {
  final Rect anchor;
  final List<GlassMenuItem<T>> items;
  final bool dark;
  final double minWidth, maxHeight;
  final bool showChecks;
  _MenuRoute(this.anchor, this.items, this.dark, this.minWidth, this.maxHeight, this.showChecks);

  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => true;
  @override
  String? get barrierLabel => 'menu';
  // 不用淡入淡出：聊天視窗在 macOS 上動畫有時會卡在第一格（選單就一直是透明的）；系統選單本來也是瞬間出現
  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildPage(BuildContext context, Animation<double> a, Animation<double> b) => CustomSingleChildLayout(
        delegate: _Place(anchor),
        child: _Menu<T>(this),
      );

}

class _Place extends SingleChildLayoutDelegate {
  final Rect anchor;
  _Place(this.anchor);
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints.loose(Size(c.maxWidth - 16, c.maxHeight - 16));
  @override
  Offset getPositionForChild(Size size, Size child) {
    var x = anchor.left;
    if (x + child.width > size.width - 8) x = size.width - 8 - child.width;
    var y = anchor.bottom + 3;
    if (y + child.height > size.height - 8) {
      final up = anchor.top - 3 - child.height;
      y = up >= 8 ? up : size.height - 8 - child.height;
    }
    return Offset(x.clamp(8, double.infinity), y.clamp(8, double.infinity));
  }

  @override
  bool shouldRelayout(_Place old) => old.anchor != anchor;
}

class _Menu<T> extends StatefulWidget {
  final _MenuRoute<T> r;
  const _Menu(this.r);
  @override
  State<_Menu<T>> createState() => _MenuState<T>();
}

class _MenuState<T> extends State<_Menu<T>> {
  int hover = -1;
  final focus = FocusNode();

  List<GlassMenuItem<T>> get items => widget.r.items;
  bool get dark => widget.r.dark;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());
  }

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  bool _ok(int i) => i >= 0 && i < items.length && items[i].enabled && !items[i].divider && items[i].custom == null;

  void _move(int d) {
    var i = hover;
    for (var n = 0; n < items.length; n++) {
      i = (i + d + items.length) % items.length;
      if (_ok(i)) {
        setState(() => hover = i);
        return;
      }
    }
  }

  void _pick(int i) {
    if (_ok(i)) Navigator.of(context).pop(items[i].value);
  }

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowDown) {
      _move(1);
    } else if (k == LogicalKeyboardKey.arrowUp) {
      _move(-1);
    } else if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.numpadEnter) {
      _pick(hover);
    } else if (k == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final ink = dark ? const Color(0xffececee) : const Color(0xff1d1d1f);
    final na = dark ? const Color(0x66ffffff) : const Color(0x55000000);
    final bad = dark ? const Color(0xffff8d85) : const Color(0xffd70015);
    const accent = Color(0xff0a7aff);
    final anyCheck = widget.r.showChecks && items.any((i) => i.checked);
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      if (it.divider) {
        rows.add(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Container(height: 1, color: dark ? const Color(0x24ffffff) : const Color(0x1a000000)),
        ));
        continue;
      }
      if (it.custom != null) {
        rows.add(it.custom!((v) => Navigator.of(context).pop(v)));
        continue;
      }
      final on = hover == i && it.enabled;
      final fg = !it.enabled ? na : (on ? Colors.white : (it.danger ? bad : ink));
      rows.add(MouseRegion(
        cursor: it.enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => hover = it.enabled ? i : -1),
        onExit: (_) => setState(() => hover = hover == i ? -1 : hover),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _pick(i),
          child: Container(
            height: 24,
            padding: EdgeInsets.only(left: anyCheck ? 4 : 10, right: 12),
            decoration: BoxDecoration(color: on ? (it.danger ? bad : accent) : null, borderRadius: BorderRadius.circular(5)),
            child: Row(children: [
              if (anyCheck) SizedBox(width: 20, child: it.checked ? Icon(Icons.check, size: 13, color: fg) : null),
              Flexible(
                child: Text(it.label,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: fg, height: 1.2)),
              ),
            ]),
          ),
        ),
      ));
    }
    final radius = BorderRadius.circular(10);
    return Focus(
      focusNode: focus,
      onKeyEvent: _key,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: widget.r.minWidth.clamp(0, 600), maxWidth: 420, maxHeight: widget.r.maxHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: dark ? .45 : .18), blurRadius: 24, offset: const Offset(0, 8)),
              BoxShadow(color: Colors.black.withValues(alpha: .08), blurRadius: 2),
            ],
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: Container(
                decoration: BoxDecoration(
                  color: dark ? const Color(0xb82b2c30) : const Color(0xc7f4f4f6),
                  borderRadius: radius,
                  border: Border.all(color: dark ? const Color(0x33ffffff) : const Color(0x26000000), width: .8),
                ),
                padding: const EdgeInsets.all(5),
                child: Material(
                  type: MaterialType.transparency,
                  child: SingleChildScrollView(
                    child: IntrinsicWidth(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 從某個元件的位置算出 anchor（整個視窗的座標）
Rect anchorOf(BuildContext ctx) {
  final r = ctx.findRenderObject() as RenderBox;
  final o = r.localToGlobal(Offset.zero, ancestor: Navigator.of(ctx).context.findRenderObject());
  return o & r.size;
}

/// 半透明的小對話框（和選單同一套外觀）：標題、內容、右下角按鈕
/// 問一個問題，回傳按了第幾個按鈕（第一個是主要的；關掉或按外面＝最後一個）。
/// macOS 用系統的提示框，Windows 用自己畫的對話框
Future<int> askChoice(BuildContext context, {required bool dark, required String title, required String info, required List<String> buttons}) async {
  final ch = nativeMenuChannel;
  if (ch != null) {
    final r = await ch.invokeMethod<int>('alert', {'title': title, 'info': info, 'buttons': buttons});
    return r ?? buttons.length - 1;
  }
  if (!context.mounted) return buttons.length - 1;
  final r = await showGlassDialog<int>(
    context: context,
    dark: dark,
    title: title,
    body: (_) => Text(info),
    actions: [for (var i = buttons.length - 1; i >= 0; i--) (buttons[i], () => i, i == 0, false)],
  );
  return r ?? buttons.length - 1;
}

Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required bool dark,
  required String title,
  required Widget Function(BuildContext ctx) body,
  required List<(String label, T? Function() value, bool main, bool danger)> actions,
}) {
  final ink = dark ? const Color(0xffececee) : const Color(0xff1d1d1f);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'dialog',
    barrierColor: Colors.black.withValues(alpha: dark ? .35 : .18),
    transitionDuration: Duration.zero, // 同上：不靠動畫
    transitionBuilder: (ctx, a, b, child) => child,
    pageBuilder: (ctx, a, b) {
      final radius = BorderRadius.circular(14);
      Widget btn((String, T? Function(), bool, bool) x) {
        final (label, value, main, danger) = x;
        final bg = main ? (danger ? const Color(0xffff3b30) : const Color(0xff0a7aff)) : (dark ? const Color(0x24ffffff) : const Color(0x14000000));
        return Padding(
          padding: const EdgeInsets.only(left: 8),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => Navigator.of(ctx).pop(value()),
              child: Container(
                constraints: const BoxConstraints(minWidth: 72),
                height: 28,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(7)),
                child: Text(label, style: TextStyle(fontSize: 13, color: main ? Colors.white : (danger ? const Color(0xffff3b30) : ink))),
              ),
            ),
          ),
        );
      }

      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, minWidth: 300),
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: radius, boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: dark ? .5 : .22), blurRadius: 30, offset: const Offset(0, 10)),
            ]),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 18, 16, 14),
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xd92b2c30) : const Color(0xe6f6f6f8),
                    borderRadius: radius,
                    border: Border.all(color: dark ? const Color(0x33ffffff) : const Color(0x22000000), width: .8),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: DefaultTextStyle(
                      style: TextStyle(fontSize: 13, color: ink),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: ink)),
                        const SizedBox(height: 10),
                        body(ctx),
                        const SizedBox(height: 16),
                        Row(mainAxisAlignment: MainAxisAlignment.end, children: [for (final x in actions) btn(x)]),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// 對話框裡的輸入框
Widget glassField(TextEditingController c, {required bool dark, String? label, String? hint, bool secret = false, bool autofocus = false, ValueChanged<String>? onSubmitted}) {
  final ink = dark ? const Color(0xffececee) : const Color(0xff1d1d1f);
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (label != null) Padding(padding: const EdgeInsets.only(bottom: 3), child: Text(label, style: TextStyle(fontSize: 12, color: ink.withValues(alpha: .7)))),
      TextField(
        controller: c,
        autofocus: autofocus,
        obscureText: secret,
        onSubmitted: onSubmitted,
        style: TextStyle(fontSize: 13, color: ink),
        cursorColor: const Color(0xff0a7aff),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          hintStyle: TextStyle(fontSize: 13, color: ink.withValues(alpha: .4)),
          filled: true,
          fillColor: dark ? const Color(0x1fffffff) : const Color(0xffffffff),
          contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(7), borderSide: BorderSide(color: dark ? const Color(0x33ffffff) : const Color(0x26000000))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(7), borderSide: const BorderSide(color: Color(0xff0a7aff), width: 1.5)),
        ),
      ),
    ]),
  );
}
