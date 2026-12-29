// Liquid Glass 共用元件（liquid_glass_widgets）。設定視窗和聊天視窗都用這裡的，Windows 和 macOS 一樣。
// 完整模式：macOS 用 Impeller 的多層折射；Windows 套件自己用簡化版。霧面模式（KINTOUN_GLASS=lite）：只模糊，不折射。
import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lgw;

/// 設定裡選「霧面玻璃」時 KINTOUN_GLASS=lite
bool get glassLite => Platform.environment['KINTOUN_GLASS'] == 'lite';

/// macOS 的霧面玻璃：照系統原生按鈕的樣子畫（實心、細框、淡影子），不透明也不模糊。Windows 的霧面維持模糊玻璃
bool get nativeLook => glassLite && Platform.isMacOS;

/// 原生樣子的底色：淺色白、深色灰；有指定顏色時疊在上面，一樣不透明
Color _solid(bool dark, Color? tint, {bool down = false}) {
  final base = dark ? (down ? const Color(0xff4a4a4d) : const Color(0xff3a3a3c)) : (down ? const Color(0xffe3e3e6) : Colors.white);
  return tint == null ? base : Color.alphaBlend(tint.withValues(alpha: tint.a < .5 ? 0 : tint.a), base);
}

/// 原生按鈕的細框和影子
BoxDecoration _nativeBox(bool dark, double r, Color fill, {Color? outline, bool shadow = true}) => BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: outline ?? (dark ? const Color(0x24ffffff) : const Color(0x26000000)), width: .6),
      boxShadow: shadow ? [BoxShadow(color: Colors.black.withValues(alpha: dark ? .35 : .10), blurRadius: 1.5, offset: const Offset(0, .6))] : null,
    );

/// main() 一開始呼叫（在 WidgetsFlutterBinding.ensureInitialized() 之後）：先把玻璃的特效準備好，第一個畫面就不會閃
Future<void> initGlass() async {
  if (Platform.environment['KINTOUN_DEBUG_RENDER'] != null) {
    stderr.writeln('render: ${ui.ImageFilter.isShaderFilterSupported ? 'impeller' : 'skia'} glass: ${glassLite ? 'lite' : 'full'}');
  }
  await lgw.LiquidGlassWidgets.initialize(enablePerformanceMonitor: false);
}

/// 畫質：霧面模式或大塊卡片只模糊不折射（折射在大塊白底上會出現一條條色帶）
lgw.GlassQuality? _quality(bool lite) => lite || glassLite ? lgw.GlassQuality.minimal : null;
/// 開關、拉條：預設的高級折射在 Windows 第一次按要準備 10 秒多，整個畫面卡住；標準的不到 1 秒
lgw.GlassQuality get _lens => glassLite ? lgw.GlassQuality.minimal : lgw.GlassQuality.standard;

/// 一塊玻璃（面板、膠囊、卡片的底）
class Glass extends StatelessWidget {
  final bool dark;
  final double radius;
  final Color? tint;
  final EdgeInsetsGeometry padding;
  final double? width, height;
  /// 外框線（輸入框這種要看得出邊界的）
  final Color? outline;
  final bool lite;
  final Widget child;
  const Glass({
    super.key,
    required this.dark,
    required this.child,
    this.outline,
    this.lite = false,
    this.radius = 999,
    this.tint,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final inner = outline == null
        ? Padding(padding: padding, child: child)
        : DecoratedBox(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: outline!)),
            child: Padding(padding: padding, child: child),
          );
    return SizedBox(
      width: width,
      height: height,
      child: LayoutBuilder(builder: (context, c) {
        // 999 這種「膠囊」圓角，換成真正的一半高度（套件不會自己夾）
        var r = radius;
        final short = [c.maxWidth, c.maxHeight].where((v) => v.isFinite).fold<double>(double.infinity, (a, b) => a < b ? a : b);
        if (short.isFinite && r > short / 2) r = short / 2;
        if (!short.isFinite && r > 40) r = 20;
        if (nativeLook) {
          return DecoratedBox(
            decoration: _nativeBox(dark, r, _solid(dark, tint), outline: outline, shadow: false),
            child: Padding(padding: padding, child: child),
          );
        }
        return lgw.GlassContainer(
          shape: lgw.LiquidRoundedSuperellipse(borderRadius: r),
          useOwnLayer: true,
          quality: _quality(lite),
          settings: lgw.LiquidGlassSettings(
            glassColor: tint ?? (dark ? const Color(0x2effffff) : const Color(0xccffffff)),
            blur: 8,
          ),
          child: inner,
        );
      }),
    );
  }
}

/// 按得下去的玻璃：滑過去變亮、按下去縮一下（像果凍）
class GlassTap extends StatefulWidget {
  final bool dark;
  final double radius;
  final Color? tint;
  final EdgeInsetsGeometry padding;
  final double? width, height;
  final String? tip;
  final bool enabled;
  /// 外框線和影子：白底上也看得出是一顆圓形玻璃
  final Color? outline;
  final bool shadow;
  /// 不折射（大卡片用）
  final bool lite;
  /// 按下時傳回按鈕左下角的位置（給要從按鈕下方打開的選單用）
  final void Function(Offset below)? onTap;
  final Widget child;
  const GlassTap({
    super.key,
    required this.dark,
    required this.child,
    this.onTap,
    this.radius = 999,
    this.tint,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
    this.tip,
    this.enabled = true,
    this.outline,
    this.shadow = false,
    this.lite = false,
  });

  @override
  State<GlassTap> createState() => _GlassTapState();
}

class _GlassTapState extends State<GlassTap> {
  bool _hover = false, _down = false;

  /// macOS 霧面：系統原生按鈕的樣子。按下去變暗（不縮放），沒有滑過去的亮光，和系統按鈕一樣
  Widget _native() {
    final wd = widget;
    final r = wd.radius;
    Widget w = LayoutBuilder(builder: (context, c) {
      final short = [c.maxWidth, c.maxHeight, wd.width ?? double.infinity, wd.height ?? double.infinity]
          .where((v) => v.isFinite)
          .fold<double>(double.infinity, (a, b) => a < b ? a : b);
      final rr = short.isFinite && r > short / 2 ? short / 2 : (r > 40 && !short.isFinite ? 20.0 : r);
      return Container(
        width: wd.width,
        height: wd.height,
        padding: wd.padding,
        decoration: _nativeBox(wd.dark, rr, _solid(wd.dark, wd.tint, down: _down && wd.enabled), outline: wd.outline),
        child: wd.child,
      );
    });
    w = Opacity(
      opacity: wd.enabled ? 1 : .45,
      child: MouseRegion(
        cursor: wd.enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: wd.enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: wd.enabled
              ? (_) {
                  setState(() => _down = false);
                  wd.onTap?.call(_below());
                }
              : null,
          child: w,
        ),
      ),
    );
    final tip = wd.tip;
    return tip == null || tip.isEmpty ? w : Tooltip(message: tip, child: w);
  }

  Offset _below() {
    final box = context.findRenderObject() as RenderBox?;
    return box == null ? Offset.zero : box.localToGlobal(Offset(0, box.size.height + 4));
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.tint ?? (widget.dark ? const Color(0x2effffff) : const Color(0xccffffff));
    final tint = _hover && widget.enabled ? Color.lerp(base, Colors.white, widget.dark ? .10 : .45)! : base;
    // 完整玻璃：用套件真正的 Liquid Glass 按鈕（按住會變大、跟著手指果凍般拉伸、放開彈回、亮光）
    if (!widget.lite && !glassLite && widget.enabled) {
      Widget g = lgw.GlassButton.custom(
        onTap: () => widget.onTap?.call(_below()),
        width: widget.width,
        height: widget.height,
        shape: lgw.LiquidRoundedSuperellipse(borderRadius: widget.radius),
        useOwnLayer: true,
        quality: _quality(false),
        stretch: .3,
        settings: lgw.LiquidGlassSettings(glassColor: base, blur: 8),
        label: widget.tip ?? '',
        child: Padding(padding: widget.padding, child: widget.child),
      );
      if (widget.shadow || widget.outline != null) {
        g = DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            border: widget.outline == null ? null : Border.all(color: widget.outline!, width: .8),
            boxShadow: widget.shadow
                ? [BoxShadow(color: Colors.black.withValues(alpha: widget.dark ? .40 : .12), blurRadius: 10, offset: const Offset(0, 3))]
                : null,
          ),
          child: g,
        );
      }
      g = MouseRegion(cursor: SystemMouseCursors.click, child: g);
      final tip = widget.tip;
      return tip == null || tip.isEmpty ? g : Tooltip(message: tip, child: g);
    }
    if (nativeLook) return _native();
    Widget w = AnimatedScale(
      scale: _down ? .94 : 1,
      duration: const Duration(milliseconds: 120),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          boxShadow: widget.shadow
              ? [BoxShadow(color: Colors.black.withValues(alpha: widget.dark ? .40 : .12), blurRadius: 10, offset: const Offset(0, 3))]
              : null,
        ),
        child: Glass(
          dark: widget.dark,
          radius: widget.radius,
          tint: tint,
          outline: widget.outline,
          lite: widget.lite,
          padding: widget.padding,
          width: widget.width,
          height: widget.height,
          child: widget.child,
        ),
      ),
    );
    w = Opacity(
      opacity: widget.enabled ? 1 : .45,
      child: MouseRegion(
        cursor: widget.enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: widget.enabled
              ? (_) {
                  setState(() => _down = false);
                  widget.onTap?.call(_below());
                }
              : null,
          child: w,
        ),
      ),
    );
    final tip = widget.tip;
    return tip == null || tip.isEmpty ? w : Tooltip(message: tip, child: w);
  }
}

/// 圓形的玻璃圖示按鈕
class GlassIcon extends StatelessWidget {
  final bool dark;
  final IconData icon;
  final String tip;
  final double size;
  final Color? tint, color;
  final void Function(Offset below) onTap;
  const GlassIcon({super.key, required this.dark, required this.icon, required this.tip, required this.onTap, this.size = 38, this.tint, this.color});

  @override
  Widget build(BuildContext context) {
    final ink = color ?? (dark ? const Color(0xffececee) : const Color(0xff1d1d1f));
    if (nativeLook) {
      return GlassTap(
        dark: dark,
        tint: tint,
        width: size,
        height: size,
        tip: tip,
        onTap: onTap,
        child: Center(child: Icon(icon, size: size * .5, color: ink)),
      );
    }
    {
      return Tooltip(
        message: tip,
        child: Builder(
          builder: (ctx) => lgw.GlassIconButton(
            icon: Icon(icon, size: size * .5, color: ink),
            size: size,
            iconSize: size * .5,
            tintColor: tint,
            useOwnLayer: true,
            quality: _quality(false),
            semanticLabel: tip,
            onPressed: () {
              final box = ctx.findRenderObject() as RenderBox?;
              onTap(box == null ? Offset.zero : box.localToGlobal(Offset(0, box.size.height + 4)));
            },
          ),
        ),
      );
    }
  }
}

/// 玻璃開關（Windows 用；macOS 用系統真正的開關）
class GlassSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color active, off;
  const GlassSwitch({super.key, required this.value, required this.onChanged, required this.active, required this.off});

  @override
  Widget build(BuildContext context) => lgw.GlassSwitch(
        value: value,
        onChanged: onChanged,
        activeColor: active,
        inactiveColor: off,
        width: 54,
        height: 24,
        useOwnLayer: true,
        quality: _lens,
      );
}

/// 玻璃拉條（Windows 用；macOS 用原本就像系統的那個）
class GlassSlider extends StatelessWidget {
  final double value, min, max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onEnd;
  final Color active;
  const GlassSlider({super.key, required this.value, required this.min, required this.max, required this.onChanged, this.onEnd, required this.active});

  @override
  Widget build(BuildContext context) => lgw.GlassSlider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        onChanged: onChanged,
        onChangeEnd: onEnd,
        activeColor: active,
        useOwnLayer: true,
        quality: _lens,
      );
}
