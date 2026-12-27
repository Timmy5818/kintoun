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

  @override
  void dispose() {
    search.dispose();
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
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
            child: Row(children: [
              _icon(src),
              const SizedBox(width: 6),
              Expanded(child: Text(tr('${src['name']}'), style: _s(11.5, c: _C.dim, w: FontWeight.w600, h: 1.2), overflow: TextOverflow.ellipsis)),
              Icon(shut ? Icons.chevron_right : Icons.expand_more, size: 14, color: _C.faint),
            ]),
          ),
        ),
      ));
      if (shut) continue;
      final q = search.text.trim().toLowerCase();
      for (final r in (src['rows'] as List).cast<Map>()) {
        if (r['group'] != null) {
          rows.add(Padding(padding: const EdgeInsets.fromLTRB(12, 8, 10, 2), child: Text('${r['group']}', style: _s(11, c: _C.faint, w: FontWeight.w500, h: 1.2))));
          continue;
        }
        if (q.isNotEmpty && !'${r['title']}'.toLowerCase().contains(q)) continue;
        final sel = r['key'] == chat.id;
        rows.add(GestureDetector(
          onTap: () {
            if (r['key'] != chat.id) Bridge.send({'cmd': 'open', 'id': r['key']});
          },
          onSecondaryTapDown: (d) => _rowMenu(r, d.globalPosition),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              decoration: BoxDecoration(color: sel ? _C.blue : null, borderRadius: BorderRadius.circular(7)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${r['title']}', style: _s(13, c: sel ? Colors.white : _C.ink, h: 1.3), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${r['date']}', style: _s(11, c: sel ? Colors.white70 : _C.dim, h: 1.3)),
                  ]),
                ),
                if (r['pinned'] == '1') Icon(Icons.push_pin, size: 11, color: sel ? Colors.white70 : _C.faint),
              ]),
            ),
          ),
        ));
      }
    }
    return Container(
      decoration: BoxDecoration(color: _C.d ? const Color(0xff202022) : const Color(0xfff3f3f5), border: Border(right: BorderSide(color: _C.line))),
      child: Column(children: [
        SizedBox(
          height: 44,
          child: WinDrag(child: Row(children: [
            const SizedBox(width: 6),
            _barBtn(Icons.view_sidebar_outlined, '收合側欄', () {
              chat.sideHidden = true;
              chat.notify();
            }),
            const Spacer(),
            Builder(builder: (ctx) => _barBtn(Icons.create_new_folder_outlined, '新增來源', () {
                  final b = ctx.findRenderObject() as RenderBox;
                  _addSource(b.localToGlobal(Offset(0, b.size.height)));
                })),
            _barBtn(Icons.add, '新對話', () {
              chat.picking = true;
              Bridge.send({'cmd': 'new'});
            }),
            const SizedBox(width: 6),
          ])),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(color: _C.d ? const Color(0xff2c2c2e) : const Color(0xffe6e6e9), borderRadius: BorderRadius.circular(8)),
            child: Row(children: [
              Icon(Icons.search, size: 15, color: _C.dim),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  style: _s(13, h: 1.2),
                  decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: tr('搜尋對話'), hintStyle: _s(13, c: _C.faint, h: 1.2)),
                ),
              ),
            ]),
          ),
        ),
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 12), children: rows)),
      ]),
    );
  }
}
