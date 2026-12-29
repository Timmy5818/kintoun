part of '../chat.dart';

// Flutter 自己畫的側欄（Windows；macOS 用系統側欄）

const _symbols = {
  'terminal': Icons.terminal,
  'atom': Icons.blur_on,
  'airplane': Icons.flight,
  'server.rack': Icons.dns_outlined,
  'globe': Icons.public,
  'cpu': Icons.memory,
};

Future<void> _addSource(Offset at) async {
  final i = await _flutterMenu(['新增 SSH 來源…', '新增 AI 網址…', '新增 ACP 指令…'], at, -1);
  List<String>? v;
  switch (i) {
    case 0:
      v = await _form('新增 SSH 來源', '連到 VPS 等主機，直接用那台已經裝好、登入好的 Claude Code。連線沿用你的 ~/.ssh/config（要能免密碼登入）。',
          [('名稱', '例如：家裡 VPS', false), ('主機', 'user@host 或 ~/.ssh/config 的別名', false), ('跳板（可空白）', '例如 user@jump-host', false)]);
      if (v != null) Bridge.send({'cmd': 'addSource', 'kind': 'ssh', 'name': v[0], 'host': v[1], 'jump': v[2]});
    case 1:
      v = await _form('新增 AI 網址', 'OpenAI 相容的網址（例如 Ollama、LM Studio）。金鑰存在系統的認證管理員。',
          [('名稱', '例如：家裡的 Ollama', false), ('網址', 'https://…/v1 或 http://localhost:11434/v1', false), ('模型', '例如 llama3.1', false), ('金鑰（可空白）', '', true)]);
      if (v != null) Bridge.send({'cmd': 'addSource', 'kind': 'api', 'name': v[0], 'url': v[1], 'model': v[2], 'key': v[3]});
    case 2:
      v = await _form('新增 ACP 指令', '其他支援 Agent Client Protocol 的 AI 指令。', [('名稱', '例如：Gemini CLI', false), ('指令', '例如 gemini --experimental-acp', false)]);
      if (v != null) Bridge.send({'cmd': 'addSource', 'kind': 'acp', 'name': v[0], 'command': v[1]});
  }
}

class _Side extends StatefulWidget {
  const _Side();
  @override
  State<_Side> createState() => _SideState();
}

class _SideState extends State<_Side> {
  final search = TextEditingController();
  final searchFocus = FocusNode();
  /// 剛點、還在等是不是連點兩下的那一列：先變色，不會覺得沒反應
  String? _pressed;

  @override
  void dispose() {
    search.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  Widget _icon(Map src) {
    final img = src['image'];
    if (img is String && File(img).existsSync()) {
      return ClipRRect(borderRadius: BorderRadius.circular(3), child: Image.file(File(img), width: 14, height: 14, fit: BoxFit.cover));
    }
    final sym = '${src['symbol']}';
    if (sym.startsWith('logo:')) {
      final name = sym.substring(5);
      // Copilot 的官方圖示是單色，跟著文字顏色
      return Image.asset('assets/ai/$name.png', width: 16, height: 16, color: name == 'copilot' ? _C.ink : null);
    }
    return Icon(_symbols[sym] ?? Icons.chat_bubble_outline, size: 16, color: _C.dim);
  }

  Future<void> _sourceMenu(Map src, Offset at) async {
    final id = '${src['id']}';
    final items = ['在這裡開新對話', if (src['remote'] == true) '重新整理', '-', '更換圖示…', '使用預設圖示', '重新命名…', if (src['removable'] == true) ...['-', '移除這個來源…']];
    final i = await _flutterMenu(items, at, -1);
    if (i < 0) return;
    switch (items[i]) {
      case '在這裡開新對話':
        chat.picking = true;
        Bridge.send({'cmd': 'new', 'source': id});
      case '重新整理':
        Bridge.send({'cmd': 'refresh'});
      case '更換圖示…':
        final f = await openFile(acceptedTypeGroups: [XTypeGroup(label: tr('圖片'), extensions: ['png', 'jpg', 'jpeg', 'gif', 'webp'])]);
        if (f != null) Bridge.send({'cmd': 'icon', 'source': id, 'path': f.path});
      case '使用預設圖示':
        Bridge.send({'cmd': 'icon', 'source': id, 'path': null});
      case '重新命名…':
        final n = await _promptDialog('重新命名', '${src['name']}');
        if (n != null && n.isNotEmpty) Bridge.send({'cmd': 'rename', 'source': id, 'name': n});
      case '移除這個來源…':
        if (await _confirm('移除「${src['name']}」？', '只會從側欄移除，不會刪除那邊的對話紀錄。', '移除')) Bridge.send({'cmd': 'removeSource', 'source': id});
    }
  }

  Future<void> _rowMenu(Map r, Offset at) async {
    final pinned = r['pinned'] == '1';
    final items = [pinned ? '取消釘選' : '釘選', '重新命名…', '在新視窗中打開', '-', '刪除…'];
    final i = await _flutterMenu(items, at, -1);
    final key = '${r['key']}';
    switch (i) {
      case 0:
        Bridge.send({'cmd': 'pin', 'id': key, 'on': !pinned});
      case 1:
        final t = await _promptDialog('重新命名對話', '${r['title']}');
        if (t != null && t.isNotEmpty) {
          Bridge.send({'cmd': 'retitle', 'id': key, 'title': t});
          if (key == chat.id) chat.title = t;
        }
      case 2:
        Bridge.send({'cmd': 'window', 'id': key});
      case 4:
        if (await _confirm('刪除「${r['title']}」？', '對話紀錄會移到資源回收筒，需要時可以救回來。', '刪除')) Bridge.send({'cmd': 'delete', 'id': key});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_pressed == chat.id) _pressed = null;
    final rows = <Widget>[];
    for (final src in chat.side) {
      final id = '${src['id']}';
      final shut = chat.collapsed.contains(id) || (src['collapsed'] == true && !chat.collapsed.contains('open:$id'));
      rows.add(GestureDetector(
        onTap: () {
          if (shut) {
            chat.collapsed.remove(id);
            chat.collapsed.add('open:$id');
          } else {
            chat.collapsed.add(id);
            chat.collapsed.remove('open:$id');
          }
          Bridge.send({'cmd': 'collapse', 'source': id, 'collapsed': !shut});
          chat.notify();
        },
        onSecondaryTapDown: (d) => _sourceMenu(src, d.globalPosition),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 9, 12, 7),
            child: Row(children: [
              _icon(src),
              const SizedBox(width: 7),
              Expanded(child: Text(tr('${src['name']}'), style: _s(13, c: _C.dim, w: FontWeight.w600, h: 1.2), overflow: TextOverflow.ellipsis)),
              Icon(shut ? Icons.chevron_right : Icons.expand_more, size: 14, color: _C.faint),
            ]),
          ),
        ),
      ));
      if (shut) continue;
      final q = search.text.trim().toLowerCase();
      final list = (src['rows'] as List).cast<Map>().where((r) => r['group'] != null || q.isEmpty || '${r['title']}'.toLowerCase().contains(q)).toList();
      for (final (n, r) in list.indexed) {
        if (r['group'] != null) {
          rows.add(Padding(padding: const EdgeInsets.fromLTRB(26, 6, 12, 3), child: Text('${r['group']}', style: _s(11, c: _C.dim, w: FontWeight.w500, h: 1.2))));
          continue;
        }
        final sel = r['key'] == chat.id;
        final line = !sel && n + 1 < list.length && list[n + 1]['group'] == null; // 下一列也是對話才畫分隔線
        rows.add(GestureDetector(
          onTap: () {
            if (r['key'] != chat.id) Bridge.send({'cmd': 'open', 'id': r['key']});
          },
          // 連點兩下：用新視窗打開，這個視窗留在原本的對話（換對話會停掉正在跑的回答）
          onDoubleTap: () {
            setState(() => _pressed = null);
            Bridge.send({'cmd': 'window', 'id': r['key']});
          },
          onSecondaryTapDown: (d) => _rowMenu(r, d.globalPosition),
          child: Listener(
            onPointerDown: (e) {
              if (e.buttons == kPrimaryButton) setState(() => _pressed = '${r['key']}');
            },
            child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              foregroundDecoration: line ? _RowLine(_C.line) : null,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 1),
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                decoration: BoxDecoration(color: sel || r['key'] == _pressed ? _C.ink.withValues(alpha: .08) : null, borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                 Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    if (r['pinned'] == '1') Padding(padding: const EdgeInsetsDirectional.only(end: 4), child: Icon(Icons.push_pin, size: 12, color: _C.ink)),
                    Expanded(child: Text('${r['title']}', style: _s(13, c: sel ? _C.blue : null, w: FontWeight.w600, h: 1.3), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ]),
                  const SizedBox(height: 2),
                  Text('${r['date']}', style: _s(11, c: _C.dim, h: 1.3)),
                 ])),
                 // 正在跑：右邊垂直置中轉圈圈
                 if (r['busy'] == '1') Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: _Dots(color: _C.spin, size: 20)),
                ]),
              ),
            ),
           ),
          ),
        ));
      }
    }
    // 浮在視窗上的圓角面板（跟 macOS 26 的側欄一樣），四周留 8
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 8, 0, 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _C.sc != null ? p.side : (_C.d ? const Color(0xff28282a) : const Color(0xfff6f6f7)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: _C.d ? .35 : .10), blurRadius: 8, offset: const Offset(0, 1))],
      ),
      foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: _C.line, width: .5)),
      child: Column(children: [
        SizedBox(
          height: _barH - 16, // 上面已經留 8：中線剛好跟右邊工具列一樣
          child: WinDrag(child: Row(children: [const Spacer(), ..._sideBtns(), const SizedBox(width: 6)])),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: _SearchBox(controller: search, focus: searchFocus, hint: '搜尋對話', onChanged: (_) => setState(() {})),
        ),
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 12), children: rows)),
      ]),
    );
  }
}

/// 對話之間的分隔線：左右縮進去，不佔高度
class _RowLine extends Decoration {
  final Color color;
  const _RowLine(this.color);
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _RowLinePainter(color);
}

class _RowLinePainter extends BoxPainter {
  final Color color;
  _RowLinePainter(this.color);
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final s = cfg.size!;
    canvas.drawRect(Rect.fromLTWH(offset.dx + 14, offset.dy + s.height - 1, s.width - 28, 1), Paint()..color = color);
  }
}
