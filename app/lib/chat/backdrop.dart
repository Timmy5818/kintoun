part of '../chat.dart';

// 對話區後面的背景圖和角落的桌面寵物

// ───────────────────────── 背景圖與角落的桌面寵物 ─────────────────────────

/// 對話區後面墊背景圖，角落放桌面寵物（點不到，不擋操作）
class ChatBackdrop extends StatelessWidget {
  final Widget child;
  const ChatBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: chat, builder: (context, _) => _stack());
  /// 角落人物要顯示嗎：只在打開的對話裡（新對話選 AI、剛打開的空白畫面不顯示）
  static bool get petShown => chat.pet && chat.opened && !(chat.picking && chat.msgs.isEmpty);

  Widget _stack() => LayoutBuilder(builder: (context, box) {
        // 人物不能擋到任何東西：對話欄（預設最寬 760）置中，兩旁空白夠放就放旁邊；不夠就把對話區往另一邊擠，讓出位置
        final size = math.min(chat.petSize, math.min(box.maxWidth, box.maxHeight) * .25);
        final need = petShown ? size + 28 : 0.0;
        final margin = (box.maxWidth - chat.width) / 2;
        final pad = need > margin || chat.gitOpen ? need : 0.0; // Git 面板打開時旁邊不是空白，一定要讓出位置
        final right = chat.petCorner.endsWith('r');
        return Stack(fit: StackFit.expand, children: [
          ColoredBox(color: _C.bg),
          if (chat.bg != null && chat.bgOpacity > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: ChatBg(
                  path: chat.bg!,
                  opacity: chat.bgOpacity,
                  fit: chat.bgFit,
                  zoom: chat.bgZoom,
                  x: chat.bgX,
                  y: chat.bgY,
                  blur: chat.bgBlur,
                ),
              ),
            ),
          Padding(padding: EdgeInsets.only(left: right ? 0 : pad, right: right ? pad : 0), child: child),
          if (petShown) _CornerPet(size: size),
        ]);
      });
}

/// 背景圖：怎麼放、放大、位置、模糊、透明度（設定視窗的預覽也用這個）
class ChatBg extends StatelessWidget {
  final String path, fit;
  final double opacity, zoom, x, y, blur;
  const ChatBg({super.key, required this.path, required this.opacity, required this.fit, required this.zoom, required this.x, required this.y, required this.blur});

  @override
  Widget build(BuildContext context) {
    final file = File(path);
    if (!file.existsSync()) return const SizedBox();
    final align = Alignment(x, y);
    Widget img = switch (fit) {
      'tile' => Image.file(file, repeat: ImageRepeat.repeat, alignment: align, fit: BoxFit.none, scale: 1 / zoom),
      'center' => Image.file(file, fit: BoxFit.none, alignment: align, scale: 1 / zoom),
      'contain' => Image.file(file, fit: BoxFit.contain, alignment: align),
      'fill' => Image.file(file, fit: BoxFit.fill),
      _ => Image.file(file, fit: BoxFit.cover, alignment: align),
    };
    // 填滿／完整顯示再放大：以位置為中心放大，等於裁切
    if (zoom > 1 && (fit == 'cover' || fit == 'contain')) {
      img = Transform.scale(scale: zoom, alignment: align, child: img);
    }
    if (blur > 0) {
      img = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.decal), child: img);
    }
    return ClipRect(child: Opacity(opacity: opacity, child: SizedBox.expand(child: img)));
  }
}

class _CornerPet extends StatelessWidget {
  final double size;
  const _CornerPet({required this.size});

  String get _state {
    final asking = chat.msgs.isNotEmpty && chat.msgs.last.parts.any((p) => p.type == 'ask' && p.answer == null);
    if (asking) return 'waiting';
    if (chat.busy) return 'working';
    if (chat.doneAt != null && DateTime.now().difference(chat.doneAt!) < const Duration(seconds: 8)) return 'happy';
    return 'idle';
  }

  @override
  Widget build(BuildContext context) {
    final st = _state;
    // 做完的開心動畫：時間到換回平常
    if (st == 'happy') Future.delayed(const Duration(seconds: 8, milliseconds: 50), chat.notify);
    final path = chat.petPaths[st] ?? chat.petPaths['idle'];
    if (chat.petPaths[st] == null && chat.petAsked.add(st)) Bridge.send({'cmd': 'petClip', 'state': st});
    if (path == null) return const SizedBox();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final right = chat.petCorner.endsWith('r');
    final bottom = chat.petCorner.startsWith('b');
    return Positioned(
      right: right ? 14 : null,
      left: right ? null : 14,
      bottom: bottom ? 14 : null,
      top: bottom ? null : topPad + 10, // 上面的角落放在工具列下面
      width: size,
      height: size,
      child: IgnorePointer(
        child: Image.file(File(path), key: ValueKey(path), fit: BoxFit.contain, cacheWidth: (size * dpr).round(), gaplessPlayback: true),
      ),
    );
  }
}
