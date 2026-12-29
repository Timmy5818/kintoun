part of '../chat.dart';

// Flutter 自己畫的上方工具列（Windows）：標題、對話內搜尋、更多選單、視窗按鈕

Widget _barBtn(IconData ic, String tip, VoidCallback onTap, {String? label}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: GlassTap(
        dark: _C.d,
        tip: tr(tip),
        height: 32,
        width: label == null ? 32 : null,
        padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 12),
        onTap: (_) => onTap(),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(ic, size: 17, color: _C.ink),
          if (label != null) ...[const SizedBox(width: 5), Text(tr(label), style: _s(12.5, h: 1.2))],
        ]),
      ),
    );

/// 上方工具列的高度（跟 macOS 一樣）；側欄那一排的按鈕也要跟它同一條中線
const _barH = 52.0;

/// 收合側欄、新增來源：平常在側欄右上角，側欄收起來時移到右邊的工具列（跟 macOS 一樣）
List<Widget> _sideBtns() => [
      _barBtn(Icons.view_sidebar_outlined, chat.sideHidden ? '打開側欄' : '收合側欄', () {
        chat.sideHidden = !chat.sideHidden;
        chat.notify();
      }),
      Builder(builder: (ctx) => _barBtn(Icons.create_new_folder_outlined, '新增來源', () {
            final b = ctx.findRenderObject() as RenderBox;
            _addSource(b.localToGlobal(Offset(0, b.size.height)));
          })),
    ];

/// 膠囊形的搜尋框（側欄和工具列共用）：點進去出現藍框，有字時右邊可以清掉
class _SearchBox extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focus;
  final String hint;
  final ValueChanged<String> onChanged;
  const _SearchBox({required this.controller, required this.focus, required this.hint, required this.onChanged});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([controller, focus]),
        builder: (context, _) => Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: _C.d ? const Color(0x1fffffff) : const Color(0x14000000),
            borderRadius: BorderRadius.circular(14),
          ),
          foregroundDecoration: focus.hasFocus ? BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: _C.blue, width: 1.5)) : null,
          child: Row(children: [
            Icon(Icons.search, size: 16, color: _C.dim),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focus,
                onChanged: onChanged,
                style: _s(12.5, h: 1.2),
                cursorColor: _C.blue,
                decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: tr(hint), hintStyle: _s(12.5, c: _C.dim, h: 1.2), hintMaxLines: 1),
              ),
            ),
            if (controller.text.isNotEmpty)
              GestureDetector(
                onTap: () {
                  controller.clear();
                  onChanged('');
                },
                child: Icon(Icons.cancel, size: 15, color: _C.dim),
              ),
          ]),
        ),
      );
}

/// 右邊上方的工具列（Windows）：和 macOS 一樣——左邊「新對話」、標題放正中間（點一下可以改）、右邊是「搜尋這段對話」和「⋯」選單
class _Bar extends StatefulWidget {
  const _Bar();
  @override
  State<_Bar> createState() => _BarState();
}

final _barFind = TextEditingController();
final _barFindFocus = FocusNode();

class _BarState extends State<_Bar> {
  bool editing = false;
  final c = TextEditingController();

  @override
  void initState() {
    super.initState();
    chat.addListener(_sync);
  }

  /// 換對話時搜尋被清掉：框裡的字也要清掉
  void _sync() {
    if (chat.find.isEmpty && _barFind.text.isNotEmpty && !_barFindFocus.hasFocus) _barFind.clear();
  }

  @override
  void dispose() {
    chat.removeListener(_sync);
    c.dispose();
    super.dispose();
  }

  void _done() {
    final t = c.text.trim();
    setState(() => editing = false);
    if (t.isEmpty || t == chat.title || chat.id == null) return;
    chat.title = t;
    Bridge.send({'cmd': 'retitle', 'id': chat.id, 'title': t});
    chat.notify();
  }

  void _find(String q) {
    chat.find = q.trim();
    if (chat.find.isEmpty) chat.found = [];
    Bridge.send({'cmd': 'find', 'q': chat.find});
    chat.notify();
  }

  Widget _search() => SizedBox(width: 200, child: _SearchBox(controller: _barFind, focus: _barFindFocus, hint: '搜尋這段對話', onChanged: _find));

  Future<void> _more(BuildContext ctx) async {
    final b = ctx.findRenderObject() as RenderBox;
    final at = b.localToGlobal(Offset(b.size.width - 220, b.size.height));
    final i = await _flutterMenu(['Git 面板', '開啟資料夾', '-', '複製整段對話', '-', '設定…', '-', '刪除這段對話…'], at, -1);
    switch (i) {
      case 0:
        chat.gitOpen = !chat.gitOpen;
        if (chat.gitOpen) gitDo('status');
        chat.notify();
      case 1:
        if (chat.cwd.isNotEmpty) _call('openFolder', chat.cwd);
      case 3:
        if (chat.msgs.isNotEmpty) _copy(_markdown(chat.msgs), chat.start > 0 ? '已複製目前載入的對話' : '已複製整段對話');
      case 5:
        Bridge.send({'cmd': 'settings'});
      case 7:
        if (chat.id != null && await _confirm('刪除這段對話？', '對話紀錄會移到資源回收筒。', '刪除')) Bridge.send({'cmd': 'delete', 'id': chat.id});
    }
  }

  Widget _titleBox(String title) => ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: editing
                ? TextField(
                    controller: c,
                    autofocus: true,
                    textAlign: TextAlign.center,
                    onSubmitted: (_) => _done(),
                    onTapOutside: (_) => _done(),
                    style: _s(13, w: FontWeight.w600, h: 1.2),
                    decoration: const InputDecoration(isCollapsed: true, border: InputBorder.none),
                  )
                : MouseRegion(
                    cursor: chat.id == null ? MouseCursor.defer : SystemMouseCursors.text,
                    child: GestureDetector(
                      onTap: chat.id == null
                          ? null
                          : () => setState(() {
                                editing = true;
                                c.text = chat.title;
                              }),
                      child: Text(title, style: _s(13, w: FontWeight.w600, h: 1.2), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
          );

  @override
  Widget build(BuildContext context) {
    final title = chat.opened ? (chat.title.isEmpty ? tr('新對話') : chat.title) : '';
    // 新對話（還在選 AI）和剛打開的畫面不顯示搜尋和選單，換成「設定」按鈕
    final tools = chat.opened && !(chat.picking && chat.msgs.isEmpty);
    return Container(
      height: _barH,
      color: _C.bg,
      // 線畫在上面，不佔高度：按鈕才會跟側欄那排同一條中線
      foregroundDecoration: BoxDecoration(border: Border(bottom: BorderSide(color: _C.line))),
      // 標題放在左邊按鈕和右邊工具之間的空間正中間（不是整條的正中間），太長就變「…」，不會蓋到搜尋框
      child: WinDrag(child: Row(children: [
          const SizedBox(width: 6),
          if (chat.sideHidden) ..._sideBtns(),
          _barBtn(Icons.add, '新對話', () {
            chat.picking = true;
            Bridge.send({'cmd': 'new'});
          }),
          Expanded(child: Center(child: _titleBox(title))),
          if (tools) ...[
            _search(),
            const SizedBox(width: 6),
            Builder(builder: (ctx) => _barBtn(Icons.more_horiz, '更多', () => _more(ctx))),
          ] else
            _barBtn(Icons.settings_outlined, '設定', () => Bridge.send({'cmd': 'settings'})),
          // Windows：右上角是自己畫的最小化、最大化、關閉
          if (Platform.isWindows) ...[const SizedBox(width: 6), WinCaption(dark: _C.d, height: _barH - 1)] else const SizedBox(width: 8),
        ])),
    );
  }
}
