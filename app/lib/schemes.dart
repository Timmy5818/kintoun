// 聊天的配色方案（像 Tabby 的 Color scheme）：底色、文字、泡泡、程式碼、強調色、程式碼上色
import 'package:material_ui/material_ui.dart';

class Scheme {
  final String name;
  final bool dark;
  final Color bg, ink, bubble, code, accent, kw, str, num, com;
  const Scheme(this.name, this.dark, this.bg, this.ink, this.bubble, this.code, this.accent, this.kw, this.str, this.num, this.com);
  Color get dim => ink.withValues(alpha: .62);
  Color get faint => ink.withValues(alpha: .32);
  Color get line => ink.withValues(alpha: .14);
}

/// 沒選方案時的淺色、深色（顏色跟 chat/app.dart 的預設一樣，設定的預覽格子用）
const plainLight = Scheme('', false, Color(0xffffffff), Color(0xff1d1d1f), Color(0xffefeff1), Color(0xfff5f5f7), Color(0xff0a84ff),
    Color(0xffad3da4), Color(0xffd12f1b), Color(0xff272ad8), Color(0xff707f8c));
const plainDark = Scheme('', true, Color(0xff1e1e1e), Color(0xffececee), Color(0xff2f2f31), Color(0xff161618), Color(0xff0a84ff),
    Color(0xffff7ab2), Color(0xffff8170), Color(0xffd9c97c), Color(0xff7f8c98));

/// 代碼 → 方案。空字串＝系統預設（跟著深淺色）
const schemes = <String, Scheme>{
  'github': Scheme('GitHub Light', false, Color(0xffffffff), Color(0xff1f2328), Color(0xfff6f8fa), Color(0xfff6f8fa), Color(0xff0969da),
      Color(0xffcf222e), Color(0xff0a3069), Color(0xff0550ae), Color(0xff6e7781)),
  'solarized-light': Scheme('Solarized Light', false, Color(0xfffdf6e3), Color(0xff586e75), Color(0xffeee8d5), Color(0xffeee8d5),
      Color(0xff268bd2), Color(0xff859900), Color(0xff2aa198), Color(0xffd33682), Color(0xff93a1a1)),
  'solarized-dark': Scheme('Solarized Dark', true, Color(0xff002b36), Color(0xff93a1a1), Color(0xff073642), Color(0xff073642),
      Color(0xff268bd2), Color(0xff859900), Color(0xff2aa198), Color(0xffd33682), Color(0xff657b83)),
  'dracula': Scheme('Dracula', true, Color(0xff282a36), Color(0xfff8f8f2), Color(0xff44475a), Color(0xff21222c), Color(0xffbd93f9),
      Color(0xffff79c6), Color(0xfff1fa8c), Color(0xffbd93f9), Color(0xff6272a4)),
  'nord': Scheme('Nord', true, Color(0xff2e3440), Color(0xffe5e9f0), Color(0xff3b4252), Color(0xff3b4252), Color(0xff88c0d0),
      Color(0xff81a1c1), Color(0xffa3be8c), Color(0xffb48ead), Color(0xff616e88)),
  'monokai': Scheme('Monokai', true, Color(0xff272822), Color(0xfff8f8f2), Color(0xff3e3d32), Color(0xff1e1f1c), Color(0xff66d9ef),
      Color(0xfff92672), Color(0xffe6db74), Color(0xffae81ff), Color(0xff75715e)),
  'one-dark': Scheme('One Dark', true, Color(0xff282c34), Color(0xffabb2bf), Color(0xff3a3f4b), Color(0xff21252b), Color(0xff61afef),
      Color(0xffc678dd), Color(0xff98c379), Color(0xffd19a66), Color(0xff5c6370)),
  'gruvbox': Scheme('Gruvbox Dark', true, Color(0xff282828), Color(0xffebdbb2), Color(0xff3c3836), Color(0xff32302f), Color(0xff83a598),
      Color(0xfffb4934), Color(0xffb8bb26), Color(0xffd3869b), Color(0xff928374)),
  'tokyo-night': Scheme('Tokyo Night', true, Color(0xff1a1b26), Color(0xffc0caf5), Color(0xff292e42), Color(0xff16161e), Color(0xff7aa2f7),
      Color(0xffbb9af7), Color(0xff9ece6a), Color(0xffff9e64), Color(0xff565f89)),
};
