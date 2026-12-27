part of '../chat.dart';

// Git 面板：改了什麼、差異、提交、切換分支

/// 右邊的 Git 面板
class _GitPanel extends StatefulWidget {
  final void Function(String, [String]) copy;
  final Widget Function(IconData, String, VoidCallback) act;
  const _GitPanel({required this.copy, required this.act});
  @override
  State<_GitPanel> createState() => _GitPanelState();
}

class _GitPanelState extends State<_GitPanel> {
  final msg = TextEditingController();

  @override
  void dispose() {
    msg.dispose();
    super.dispose();
  }

  Color _statusColor(String s) => switch (s) {
        'M' => _C.d ? const Color(0xffffd60a) : const Color(0xffb58900),
        'A' || '?' => _C.green,
        'D' => _C.red,
        _ => _C.dim,
      };

  @override
  Widget build(BuildContext context) {
    final g = chat.git;
    final files = (g['files'] as List? ?? []).cast<Map>();
    final staged = files.where((f) => f['x'] != ' ' && f['x'] != '?').length;
    return Container(
      decoration: BoxDecoration(color: _C.d ? const Color(0xff232325) : const Color(0xfffafafa), border: Border(left: BorderSide(color: _C.line))),
      padding: EdgeInsets.fromLTRB(14, 6 + topPad, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.account_tree_outlined, size: 16, color: _C.dim),
          const SizedBox(width: 6),
          Expanded(
            child: GestureDetector(
              onTapDown: (d) {
                _branchAt = d.globalPosition;
                gitDo('branches');
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: Row(children: [
                  Flexible(child: Text('${g['branch'] ?? ''}', style: _s(13, w: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                  Icon(Icons.expand_more, size: 14, color: _C.faint),
                  if ((g['ahead'] ?? 0) > 0) Text(' ↑${g['ahead']}', style: _s(12, c: _C.dim)),
                  if ((g['behind'] ?? 0) > 0) Text(' ↓${g['behind']}', style: _s(12, c: _C.dim)),
                ]),
              ),
            ),
          ),
          if (chat.gitBusy) SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.4, color: _C.dim)),
          widget.act(Icons.download_outlined, '拉取', () => gitDo('pull')),
          widget.act(Icons.upload_outlined, '推送', () => gitDo('push')),
          widget.act(Icons.refresh, '重新整理', () => gitDo('status')),
          widget.act(Icons.close, '關閉', () {
            chat.gitOpen = false;
            chat.notify();
          }),
        ]),
        if (g['error'] != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(tr('${g['error']}'), style: _s(12.5, c: _C.dim))),
        const SizedBox(height: 10),
        // 不是 Git 專案（或讀不到）時，不要再多一行「沒有變更」
        if (g['error'] == null) Row(children: [
          Text(tr(files.isEmpty ? '沒有變更' : '變更 ${files.length} 個檔案'), style: _s(12, c: _C.dim)),
          const Spacer(),
          if (files.isNotEmpty) GestureDetector(onTap: () => gitDo('stageAll'), child: Text(tr('全部勾選'), style: _s(12, c: _C.blue))),
        ]),
        const SizedBox(height: 4),
        Expanded(
          flex: 2,
          child: ListView(children: [
            for (final f in files)
              _row(f),
          ]),
        ),
        if (chat.gitDiff != null) ...[
          Row(children: [
            Expanded(child: Text(chat.gitPath ?? '', style: _s(11.5, c: _C.dim), overflow: TextOverflow.ellipsis)),
            widget.act(Icons.close, '關閉', () {
              chat.gitDiff = null;
              chat.notify();
            }),
          ]),
          Expanded(
            flex: 3,
            child: Container(
              decoration: BoxDecoration(color: _C.code, borderRadius: BorderRadius.circular(8), border: Border.all(color: _C.line)),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SelectableText.rich(TextSpan(children: [
                    for (final l in chat.gitDiff!.split('\n').take(3000))
                      TextSpan(
                        text: '$l\n',
                        style: _m(11.5, l.startsWith('+') && !l.startsWith('+++') ? _C.green : l.startsWith('-') && !l.startsWith('---') ? _C.red : l.startsWith('@@') ? _C.blue : _C.ink),
                      ),
                  ])),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: _C.field, borderRadius: BorderRadius.circular(10), border: Border.all(color: _C.line)),
          child: TextField(
            controller: msg,
            minLines: 2,
            maxLines: 5,
            style: _s(13, h: 1.4),
            decoration: InputDecoration(isCollapsed: true, border: InputBorder.none, hintText: tr('提交說明'), hintStyle: _s(13, c: _C.faint, h: 1.4)),
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () {
            if (staged == 0) {
              chat.toast.value = tr('先勾選要提交的檔案');
              return;
            }
            if (msg.text.trim().isEmpty) {
              chat.toast.value = tr('請寫提交說明');
              return;
            }
            gitDo('commit', arg: msg.text.trim());
            msg.clear();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(color: staged > 0 ? _C.blue : _C.bubble, borderRadius: BorderRadius.circular(8)),
            child: Text(tr(staged > 0 ? '提交 $staged 個檔案' : '提交'), textAlign: TextAlign.center, style: _s(13, c: staged > 0 ? Colors.white : _C.dim, w: FontWeight.w500, h: 1.3)),
          ),
        ),
        if ((g['log'] as List? ?? []).isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(tr('最近的提交'), style: _s(11.5, c: _C.dim)),
          for (final l in (g['log'] as List).take(5)) Text('$l', style: _m(11, _C.dim), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ]),
    );
  }

  Widget _row(Map f) {
    final x = '${f['x']}', y = '${f['y']}', p = '${f['path']}';
    final staged = x != ' ' && x != '?';
    final st = x == '?' ? 'U' : (staged ? x : y);
    return GestureDetector(
      onTap: () => gitDo('diff', path: p),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          color: chat.gitPath == p && chat.gitDiff != null ? _C.bubble : null,
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            GestureDetector(
              onTap: () => gitDo(staged ? 'unstage' : 'stage', path: p),
              child: Icon(staged ? Icons.check_box : Icons.check_box_outline_blank, size: 16, color: staged ? _C.blue : _C.dim),
            ),
            const SizedBox(width: 6),
            Expanded(child: Text(p, style: _s(12.5, h: 1.3), overflow: TextOverflow.ellipsis)),
            Text(st, style: _m(11.5, _statusColor(st == 'U' ? '?' : st))),
          ]),
        ),
      ),
    );
  }
}

// ── Windows：Flutter 畫的側欄與工具列（macOS 用系統的）──
