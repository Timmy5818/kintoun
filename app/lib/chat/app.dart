part of '../chat.dart';

// 聊天視窗的 App 外殼、顏色（_C）和文字樣式

class ChatApp extends StatelessWidget {
  const ChatApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: chat, builder: (context, _) => _app(context));
  }

  Widget _app(BuildContext context) {
    p = Pal.pick(chat.scheme, chat.theme, MediaQuery.platformBrightnessOf(context) == Brightness.dark);
    final dark = p.dark;
    return MaterialApp(
      // 設定裡的文字大小：14 是原本的大小
      builder: (context, child) => RepaintBoundary(
        key: chatShotKey,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(chat.font / 14)),
          child: WinRound(line: _C.line, child: Directionality(textDirection: i18n.rtl ? TextDirection.rtl : TextDirection.ltr, child: child!)),
        ),
      ),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor: Colors.transparent,
        fontFamilyFallback: fonts,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        textSelectionTheme: TextSelectionThemeData(selectionColor: _C.blue.withValues(alpha: .3), cursorColor: _C.blue),
      ),
      navigatorKey: navKey,
      home: Scaffold(
        body: ListenableBuilder(
          listenable: chat,
          builder: (context, _) => nativeUi
              ? const ChatBackdrop(child: _Pane())
              : ColoredBox(color: _C.bg, child: Row(children: [
                  if (!chat.sideHidden) SizedBox(width: 270, child: _Side()),
                  Expanded(child: Column(children: [_Bar(), const Expanded(child: ChatBackdrop(child: _Pane()))])),
                ])),
        ),
      ),
    );
  }
}

/// 顏色：照 macOS 26 的系統顏色
class _C {
  static bool get d => chat.previewDark ?? p.dark;
  /// 設定裡選的配色方案（沒選是 null，用系統的顏色）
  static Scheme? get sc => schemes[chat.scheme];
  static Color get bg => sc?.bg ?? (d ? const Color(0xff1e1e1e) : const Color(0xffffffff));
  static Color get bubble => sc?.bubble ?? (d ? const Color(0xff2f2f31) : const Color(0xffefeff1));
  static Color get line => sc?.line ?? (d ? const Color(0x24ffffff) : const Color(0x1a000000));
  static Color get ink => sc?.ink ?? (d ? const Color(0xffececee) : const Color(0xff1d1d1f));
  /// 轉圈圈和「思考中…」：有些佈景主題的字偏淡（Solarized、One Dark），小小的點會看不清楚，往白或黑加深一半
  static Color get spin => Color.lerp(ink, d ? Colors.white : Colors.black, .5)!;
  static Color get dim => sc?.dim ?? (d ? const Color(0x99ebebf5) : const Color(0x993c3c43));
  static Color get faint => sc?.faint ?? (d ? const Color(0x4debebf5) : const Color(0x4d3c3c43));
  static Color get blue => sc?.accent ?? (d ? const Color(0xff0a84ff) : const Color(0xff007aff));
  static Color get green => d ? const Color(0xff30d158) : const Color(0xff28a745);
  static Color get red => d ? const Color(0xffff453a) : const Color(0xffff3b30);
  static Color get code => sc?.code ?? (d ? const Color(0xff161618) : const Color(0xfff5f5f7));
  static Color get field => sc != null ? p.field : d ? const Color(0xff2a2a2c) : const Color(0xffffffff);
}

// 設定裡的字體、粗細、行高、字距（像 Tabby 那樣可以調）
FontWeight _fw(int v) => FontWeight.values[(v ~/ 100 - 1).clamp(0, 8)];
List<FontFeature>? get _liga => chat.ligatures ? null : const [FontFeature.disable('liga'), FontFeature.disable('calt')];
List<String> _fallback(List<String> base) => chat.fallbackFont.isEmpty ? base : [chat.fallbackFont, ...base];

TextStyle _s(double size, {Color? c, FontWeight w = FontWeight.w400, double h = 1.5}) => TextStyle(
      fontSize: size,
      color: c ?? _C.ink,
      // 一般字用「粗細」，粗體字用「粗體粗細」
      fontWeight: w == FontWeight.w400 ? _fw(chat.fontWeight) : (w.value >= 600 ? _fw(chat.boldWeight) : w),
      height: h >= 1.4 ? h * chat.lineHeight : h, // 內文才套行高，按鈕和小字不動
      letterSpacing: chat.letterSpacing,
      fontFamily: chat.fontFamily.isEmpty ? null : chat.fontFamily,
      fontFamilyFallback: _fallback(fonts),
      fontFeatures: _liga,
    );
TextStyle _m(double size, Color c) => TextStyle(
      fontSize: size * chat.codeScale,
      color: c,
      height: 1.5 * chat.lineHeight,
      letterSpacing: chat.letterSpacing,
      fontFamily: chat.codeFont.isEmpty ? (Platform.isWindows ? 'Consolas' : 'Menlo') : chat.codeFont,
      fontFamilyFallback: _fallback(mono),
      fontFeatures: _liga,
    );

Widget _w(Widget c) => Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: chat.width), child: SizedBox(width: double.infinity, child: c)));
