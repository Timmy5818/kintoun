// Liquid Glass 共用元件（liquid_glass_easy）。設定視窗和聊天視窗都用這裡的，Windows 和 macOS 一樣。
// macOS 用 Skia（省記憶體），Skia 上不做折射，改用「輕量玻璃」：霧面、淡色、一圈亮邊，不用多抓一次畫面。
import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lgw;

/// main() 一開始呼叫
/// 預設是完整的 Liquid Glass（會折射）；設定裡選「霧面玻璃」時 KINTOUN_GLASS=lite，兩個引擎都改畫輕量玻璃。
/// 完整模式下如果還是 Skia（例如顯示卡不支援 Impeller），套件會自己退成霧面玻璃。
bool get glassLite => Platform.environment['KINTOUN_GLASS'] == 'lite';

/// 試用：KINTOUN_GLASS_LIB=widgets 時，圓形按鈕和開關改用 liquid_glass_widgets（比較用）
final bool glassWidgets = Platform.environment['KINTOUN_GLASS_LIB'] == 'widgets';

void initGlass() {
  LiquidGlassEngine.liteGlassOnSkia = true; // Skia 不能直接折射，一律輕量玻璃
  LiquidGlassEngine.liteGlassOnImpeller = glassLite;
  if (Platform.environment['KINTOUN_DEBUG_RENDER'] != null) {
    stderr.writeln('render: ${ui.ImageFilter.isShaderFilterSupported ? 'impeller' : 'skia'} glass: ${glassLite ? 'lite' : 'full'}');
  }
}

/// 玻璃的樣式：圓角、底色（淺色模式偏白、深色模式偏透明）
/// `lite`：不折射（大面積的卡片用；折射在大塊白底上會出現一條條深淺不一的色帶）
LiquidGlassStyle glassStyle({required bool dark, double radius = 999, Color? tint, bool lite = false}) => LiquidGlassStyle(
      shape: LiquidGlassShape.continuousRoundedRectangle(cornerRadius: radius),
      color: tint ?? (dark ? const Color(0x2effffff) : const Color(0xccffffff)),
      blur: 8,
      liteGlass: lite,
    );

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
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: LiquidGlassLens(
          style: glassStyle(dark: dark, radius: radius, tint: tint, lite: lite),
          child: outline == null
              ? Padding(padding: padding, child: child)
              : DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(color: outline!),
                  ),
                  child: Padding(padding: padding, child: child),
                ),
        ),
      );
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

  Offset _below() {
    final box = context.findRenderObject() as RenderBox?;
    return box == null ? Offset.zero : box.localToGlobal(Offset(0, box.size.height + 4));
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.tint ?? (widget.dark ? const Color(0x2effffff) : const Color(0xccffffff));
    final tint = _hover && widget.enabled ? Color.lerp(base, Colors.white, widget.dark ? .10 : .45)! : base;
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
    if (glassWidgets) {
      return Tooltip(
        message: tip,
        child: Builder(
          builder: (ctx) => lgw.GlassIconButton(
            icon: Icon(icon, size: size * .5, color: color ?? (dark ? const Color(0xffececee) : const Color(0xff1d1d1f))),
            size: size,
            iconSize: size * .5,
            tintColor: tint,
            useOwnLayer: true,
            semanticLabel: tip,
            onPressed: () {
              final box = ctx.findRenderObject() as RenderBox?;
              onTap(box == null ? Offset.zero : box.localToGlobal(Offset(0, box.size.height + 4)));
            },
          ),
        ),
      );
    }
    return _easy();
  }

  Widget _easy() => GlassTap(
        dark: dark,
        tip: tip,
        width: size,
        height: size,
        tint: tint,
        onTap: onTap,
        outline: dark ? const Color(0x40ffffff) : const Color(0x24000000),
        shadow: true,
        child: Center(child: Icon(icon, size: size * .5, color: color ?? (dark ? const Color(0xffececee) : const Color(0xff1d1d1f)))),
      );
}

/// 玻璃開關（Windows 用；macOS 用系統真正的開關）
class GlassSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color active;
  const GlassSwitch({super.key, required this.value, required this.onChanged, required this.active});

  @override
  Widget build(BuildContext context) => glassWidgets
      ? lgw.GlassSwitch(
          value: value,
          onChanged: onChanged,
          activeColor: active,
          width: 54,
          height: 24,
          useOwnLayer: true,
        )
      : Opacity(
        opacity: onChanged == null ? .45 : 1,
        child: IgnorePointer(
          ignoring: onChanged == null,
          child: LiquidGlassSwitch(
            value: value,
            onChanged: (v) => onChanged?.call(v),
            activeColor: active,
            // 整顆等比例縮小（63×28 → 約 54×24）。只改 width/height 會讓圓鈕塞滿整個開關
            layout: const LiquidGlassSwitchLayout().scaled(.86),
          ),
        ),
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
  Widget build(BuildContext context) => LiquidGlassSlider(
        value: value.clamp(min, max),
        minimumValue: min,
        maximumValue: max,
        onChanged: onChanged,
        onChangeEnd: onEnd,
        activeColor: active,
      );
}
