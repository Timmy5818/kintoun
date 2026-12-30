part of '../chat.dart';

// 把訊息畫出來（Markdown、程式碼、表格、工具、權限卡片），以及設定視窗用的預覽

/// 訊息的排版（Markdown、表格、程式碼）。聊天視窗和設定裡的預覽共用，預覽才會跟實際一樣
mixin _Render<T extends StatefulWidget> on State<T> {
  // ── 工具執行過程 ──

  static const _verbs = {
    'Bash': ('執行', Icons.terminal, 'command'),
    'Read': ('讀取', Icons.description_outlined, 'file_path'),
    'Write': ('寫入', Icons.note_add_outlined, 'file_path'),
    'Edit': ('修改', Icons.edit_note, 'file_path'),
    'MultiEdit': ('修改', Icons.edit_note, 'file_path'),
    'NotebookEdit': ('修改', Icons.edit_note, 'notebook_path'),
    'Grep': ('搜尋', Icons.search, 'pattern'),
    'Glob': ('找檔案', Icons.folder_open_outlined, 'pattern'),
    'WebFetch': ('讀網頁', Icons.public, 'url'),
    'WebSearch': ('搜尋網路', Icons.travel_explore, 'query'),
    'Task': ('交給助手', Icons.group_outlined, 'description'),
    'Agent': ('交給助手', Icons.group_outlined, 'description'),
    'TodoWrite': ('更新待辦', Icons.checklist, ''),
  };

  Widget _tool(Part x) {
    final v = _verbs[x.name];
    final inp = x.input is Map ? x.input as Map : const {};
    var target = v == null || v.$3.isEmpty ? '' : '${inp[v.$3] ?? ''}';
    if (v == null) target = inp.values.whereType<String>().firstOrNull ?? '';
    if (target == x.name) target = '';
    if (x.name == 'Read' || x.name == 'Write' || x.name.contains('Edit')) {
      if (chat.cwd.isNotEmpty && target.startsWith('${chat.cwd}/')) target = target.substring(chat.cwd.length + 1);
    }
    target = target.split('\n').first;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      GestureDetector(
        onTap: () => setState(() => x.open = !x.open),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Row(children: [
            Icon(v?.$2 ?? Icons.extension_outlined, size: 15, color: _C.dim),
            const SizedBox(width: 8),
            Text(tr(v?.$1 ?? x.name), style: _s(13, c: _C.dim)),
            const SizedBox(width: 6),
            Flexible(child: Text(target, style: _m(12.5, _C.ink), textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 6),
            if (x.ok == true) Icon(Icons.check, size: 14, color: _C.green),
            if (x.ok == false) Icon(Icons.close, size: 14, color: _C.red),
            // 沒有結果、對話也沒在跑＝中途被停掉，不要一直轉
            if (x.ok == null && chat.working) _Dots(color: _C.spin, size: 16),
            const SizedBox(width: 4),
            Icon(x.open ? Icons.keyboard_arrow_down : Icons.chevron_right, size: 16, color: _C.faint),
          ]),
        ),
      ),
      if (x.open)
        Padding(
          padding: const EdgeInsets.fromLTRB(23, 6, 0, 4),
          child: _box([
            if (x.name == 'Bash') '\$ ${inp['command'] ?? ''}',
            if (x.name.contains('Edit') && inp['old_string'] != null) '− ${inp['old_string']}\n+ ${inp['new_string']}',
            if (x.output != null && x.output!.isNotEmpty) _clip(x.output!),
          ].join('\n\n')),
        ),
    ]);
  }

  String _clip(String s) => s.length > 6000 ? '${s.substring(0, 6000)}\n…（${tr('後面還有')} ${s.length - 6000}）' : s;

  // ── 權限詢問 ──

  static bool _cmd(Part x) => x.name == 'Bash' || x.name == 'PowerShell';

  Widget _ask(Part x) {
    final v = _verbs[x.name];
    final inp = x.input is Map ? x.input as Map : const {};
    final detail = switch (x.name) {
      'Bash' => '${inp['command'] ?? ''}',
      'Write' || 'Read' || 'Edit' || 'MultiEdit' => '${inp['file_path'] ?? ''}',
      'WebFetch' => '${inp['url'] ?? ''}',
      _ => inp.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
    };
    final verb = v?.$1 ?? x.name; // 翻譯時連動作一起換（AI 想要執行 → AI wants to run）
    final done = x.answer != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: _C.sc != null ? p.card : (_C.d ? const Color(0xff262628) : const Color(0xfff6f6f7)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: done ? _C.line : _C.blue.withValues(alpha: .5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(v?.$2 ?? Icons.shield_outlined, size: 16, color: done ? _C.dim : _C.blue),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('AI 想要$verb'), style: _s(13, w: FontWeight.w600))),
          if (done)
            Text(tr(switch (x.answer) { 'deny' => '已拒絕', 'expired' => '已取消', 'always' => _cmd(x) ? '這次對話都允許這個指令' : '這次對話都允許', _ => '已允許' }),
                style: _s(12, c: _C.dim)),
        ]),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: _C.code, borderRadius: BorderRadius.circular(8)),
            child: Text(detail.length > 2000 ? '${detail.substring(0, 2000)}…' : detail, style: _m(12.5, _C.ink), textDirection: TextDirection.ltr),
          ),
        ],
        if (!done) ...[
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            _pill('拒絕', () => answer(x, 'deny')),
            const SizedBox(width: 8),
            // 執行指令只記住同一個指令，其他的還是會再問
            _pill(_cmd(x) ? '這次對話都允許這個指令' : '這次對話都允許', () => answer(x, 'always')),
            const SizedBox(width: 8),
            _pill('允許', () => answer(x, 'allow'), primary: true),
          ]),
        ],
      ]),
    );
  }

  Widget _pill(String s, VoidCallback onTap, {bool primary = false}) => GlassTap(
        dark: _C.d,
        tint: primary ? _C.blue.withValues(alpha: .92) : null,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
        onTap: (_) => onTap(),
        child: Text(tr(s), style: _s(13, c: primary ? Colors.white : _C.ink, w: FontWeight.w500, h: 1.3)),
      );

  Widget _act(IconData ic, String tip, VoidCallback onTap) => Tooltip(
        message: tr(tip),
        child: GestureDetector(
          onTap: onTap,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Padding(padding: const EdgeInsets.all(4), child: Icon(ic, size: 15, color: _C.dim)),
          ),
        ),
      );

  /// 程式碼在哪種語言都是由左到右
  Widget _box(String s, {String? lang, bool copy = false}) => Directionality(textDirection: TextDirection.ltr, child: _codeBox(s, lang, copy));

  Widget _codeBox(String s, String? lang, bool copy) => Container(
        width: double.infinity,
        decoration: BoxDecoration(color: _C.code, borderRadius: BorderRadius.circular(10), border: Border.all(color: _C.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (copy || (lang != null && lang.isNotEmpty))
            Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _C.line))),
              child: Row(children: [
                Text(lang ?? '', style: _s(11.5, c: _C.dim, h: 1.2)),
                const Spacer(),
                if (copy) _act(Icons.copy_outlined, '複製程式碼', () => _copy(s)),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Text.rich(copy ? _hl(s, lang ?? '') : TextSpan(text: s), style: _m(12, _C.ink))),
          ),
        ]),
      );

  /// 簡單的程式碼上色：註解、字串、數字、常見關鍵字（不求完美，但比單色好讀）
  static const _kw = {
    'fn', 'let', 'mut', 'pub', 'use', 'mod', 'impl', 'struct', 'enum', 'match', 'if', 'else', 'for', 'while', 'loop', 'return', 'break',
    'continue', 'in', 'as', 'const', 'static', 'trait', 'where', 'self', 'Self', 'true', 'false', 'null', 'None', 'Some', 'Ok', 'Err',
    'class', 'def', 'import', 'from', 'with', 'try', 'except', 'finally', 'raise', 'lambda', 'yield', 'async', 'await', 'new', 'final',
    'var', 'function', 'export', 'default', 'extends', 'interface', 'type', 'void', 'int', 'double', 'bool', 'String', 'public', 'private',
    'protected', 'package', 'func', 'go', 'defer', 'case', 'switch', 'then', 'fi', 'do', 'done', 'echo', 'local', 'elif', 'and', 'or', 'not',
  };

  TextSpan _hl(String code, String lang) {
    final hash = {'sh', 'bash', 'zsh', 'shell', 'python', 'py', 'ruby', 'rb', 'yaml', 'yml', 'toml', 'dockerfile', 'make'}.contains(lang.toLowerCase());
    final kw = _C.sc?.kw ?? (_C.d ? const Color(0xffff7ab2) : const Color(0xffad3da4));
    final str = _C.sc?.str ?? (_C.d ? const Color(0xfffc6a5d) : const Color(0xffc41a16));
    final num = _C.sc?.num ?? (_C.d ? const Color(0xffd9c97c) : const Color(0xff1c00cf));
    final com = _C.sc?.com ?? (_C.d ? const Color(0xff7f8c98) : const Color(0xff5d6c79));
    final re = RegExp(hash
        ? r'''(#[^\n]*)|("(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')|(\b\d+(?:\.\d+)?\b)|(\b[A-Za-z_]\w*\b)'''
        : r'''(//[^\n]*|/\*[\s\S]*?\*/)|("(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*'|`[^`]*`)|(\b\d+(?:\.\d+)?\b)|(\b[A-Za-z_]\w*\b)''');
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in re.allMatches(code)) {
      if (m.start > at) spans.add(TextSpan(text: code.substring(at, m.start)));
      final t = m.group(0)!;
      final c = m.group(1) != null
          ? com
          : m.group(2) != null
              ? str
              : m.group(3) != null
                  ? num
                  : (_kw.contains(t) ? kw : null);
      spans.add(TextSpan(text: t, style: c == null ? null : TextStyle(color: c)));
      at = m.end;
    }
    if (at < code.length) spans.add(TextSpan(text: code.substring(at)));
    return TextSpan(children: spans);
  }

  // ── Markdown（基本：標題、清單、粗體、行內程式碼、程式碼區塊）──

  Widget _md(String src) {
    final out = <Widget>[];
    final lines = src.split('\n');
    var i = 0;
    final para = <String>[];
    void flush() {
      if (para.isEmpty) return;
      out.add(Padding(padding: EdgeInsets.only(bottom: 6 * chat.para), child: Text.rich(_inline(para.join('\n'), _s(14, h: 1.65)))));
      para.clear();
    }

    while (i < lines.length) {
      final l = lines[i];
      final fence = RegExp(r'^\s*```(\S*)').firstMatch(l);
      if (fence != null) {
        flush();
        final code = <String>[];
        i++;
        while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
          code.add(lines[i++]);
        }
        i++;
        out.add(Padding(padding: EdgeInsets.only(bottom: 8 * chat.para), child: _box(code.join('\n'), lang: fence.group(1), copy: true)));
        continue;
      }
      // 表格：| a | b | 下一行是 |---|---|
      if (l.trimLeft().startsWith('|') && i + 1 < lines.length && RegExp(r'^\s*\|?\s*:?-{2,}').hasMatch(lines[i + 1])) {
        flush();
        List<String> cells(String r) {
          var t = r.trim();
          if (t.startsWith('|')) t = t.substring(1);
          if (t.endsWith('|')) t = t.substring(0, t.length - 1);
          return t.split('|').map((c) => c.trim()).toList();
        }
        final head = cells(l);
        final rows = <List<String>>[];
        i += 2;
        while (i < lines.length && lines[i].trimLeft().startsWith('|')) {
          rows.add(cells(lines[i++]));
        }
        out.add(Padding(padding: const EdgeInsets.only(top: 4, bottom: 10), child: _table(head, rows)));
        continue;
      }
      // 分隔線、引言
      if (RegExp(r'^\s*(-{3,}|\*{3,}|_{3,})\s*$').hasMatch(l)) {
        flush();
        out.add(Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Container(height: 1, color: _C.line)));
        i++;
        continue;
      }
      if (l.trimLeft().startsWith('>')) {
        flush();
        final q = <String>[];
        while (i < lines.length && lines[i].trimLeft().startsWith('>')) {
          q.add(lines[i++].trimLeft().substring(1).trimLeft());
        }
        out.add(Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(border: Border(left: BorderSide(color: _C.line, width: 3))),
          child: Text.rich(_inline(q.join('\n'), _s(14, c: _C.dim, h: 1.65))),
        ));
        continue;
      }
      final h = RegExp(r'^(#{1,4})\s+(.*)').firstMatch(l);
      final li = RegExp(r'^(\s*)([-*]|\d+\.)\s+(.*)').firstMatch(l);
      if (h != null) {
        flush();
        out.add(Padding(
          padding: EdgeInsets.only(top: 6 * chat.para, bottom: 4 * chat.para),
          child: Text.rich(_inline(h.group(2)!, _s(h.group(1)!.length <= 2 ? 16 : 14.5, w: FontWeight.w600))),
        ));
      } else if (li != null) {
        flush();
        final mark = li.group(2)!.endsWith('.') ? li.group(2)! : '•';
        out.add(Padding(
          padding: EdgeInsetsDirectional.only(start: 4.0 + li.group(1)!.length * 6, bottom: 3 * chat.para),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 18, child: Text(mark, style: _s(14, c: _C.dim, h: 1.65))),
            Expanded(child: Text.rich(_inline(li.group(3)!, _s(14, h: 1.65)))),
          ]),
        ));
      } else if (l.trim().isEmpty) {
        flush();
      } else {
        para.add(l);
      }
      i++;
    }
    flush();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: out);
  }

  /// 表格（仿 Siri）：表頭小字灰色，資料列一列有淡灰底、一列沒有
  Widget _table(List<String> head, List<List<String>> rows) {
    final n = head.length;
    Widget cell(String t, {bool header = false, bool first = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text.rich(_inline(t, header
              ? _s(11.5, c: _C.dim, w: FontWeight.w600)
              : _s(14, h: 1.45, w: first ? FontWeight.w600 : FontWeight.w400))),
        );
    // 跟對話欄一樣寬；欄位多到擠不下（每欄少於 140）才變寬、可以左右捲
    return LayoutBuilder(builder: (context, box) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: box.maxWidth, maxWidth: math.max(box.maxWidth, n * 140.0)),
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
          defaultVerticalAlignment: TableCellVerticalAlignment.top,
          children: [
            TableRow(children: [for (var c = 0; c < n; c++) cell(head[c].toUpperCase(), header: true)]),
            for (var r = 0; r < rows.length; r++)
              TableRow(
                decoration: r.isEven ? BoxDecoration(color: _C.bubble.withValues(alpha: .6), borderRadius: BorderRadius.circular(8)) : null,
                children: [for (var c = 0; c < n; c++) cell(c < rows[r].length ? rows[r][c] : '', first: c == 0)],
              ),
          ],
        ),
      ),
    ));
  }

  TextSpan _inline(String s, TextStyle base) {
    final spans = <InlineSpan>[];
    // 粗體、程式碼、連結、斜體（*字*）、刪除線（~~字~~）、直接寫出來的網址
    final re = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`|\[([^\]]+)\]\(([^)\s]+)\)|(?<![*\w])\*(?!\s)([^*\n]+?)(?<!\s)\*(?![*\w])|~~(.+?)~~|(https?://[^\s)）」』>\]。，、！？]+)');
    var at = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > at) spans.add(TextSpan(text: s.substring(at, m.start)));
      if (m.group(1) != null) {
        spans.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w600)));
      } else if (m.group(3) != null) {
        // 連結：只顯示文字，點了用系統開啟
        final url = m.group(4)!;
        spans.add(TextSpan(
          text: m.group(3),
          style: TextStyle(color: _C.blue),
          recognizer: TapGestureRecognizer()..onTap = () => openLink(url),
        ));
      } else if (m.group(5) != null) {
        spans.add(TextSpan(text: m.group(5), style: const TextStyle(fontStyle: FontStyle.italic)));
      } else if (m.group(6) != null) {
        spans.add(TextSpan(text: m.group(6), style: const TextStyle(decoration: TextDecoration.lineThrough)));
      } else if (m.group(7) != null) {
        final url = m.group(7)!;
        spans.add(TextSpan(
          text: url,
          style: TextStyle(color: _C.blue),
          recognizer: TapGestureRecognizer()..onTap = () => openLink(url),
        ));
      } else {
        spans.add(TextSpan(text: m.group(2), style: _m(base.fontSize! - 1.5, _C.ink).copyWith(backgroundColor: _C.bubble)));
      }
      at = m.end;
    }
    if (at < s.length) spans.add(TextSpan(text: s.substring(at)));
    return TextSpan(style: base, children: spans);
  }

}

/// 設定頁的文字預覽：用聊天視窗真正的排版畫一段範例
class ChatPreview extends StatefulWidget {
  final String user, reply;
  const ChatPreview({super.key, required this.user, required this.reply});
  @override
  State<ChatPreview> createState() => _ChatPreviewState();
}

class _ChatPreviewState extends State<ChatPreview> with _Render<ChatPreview> {
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
        decoration: BoxDecoration(color: _C.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: _C.line)),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(chat.font / 14)),
          child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: chat.width), child: _body())),
        ),
      );

  Widget _body() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Container(
            margin: const EdgeInsets.only(bottom: 14, left: 60),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(color: _C.bubble, borderRadius: BorderRadius.circular(18)),
            child: Text(widget.user, style: _s(14, h: 1.45)),
          ),
        ),
        _md(widget.reply),
      ]);
}

/// 設定視窗的預覽：把設定值抄進聊天的狀態，預覽才會用一樣的字和顏色
void syncChatLook(Map c, bool systemDark) {
  int n(String k, int d) => (c[k] as num? ?? d).toInt();
  chat.font = n('chat_font', 14).toDouble();
  chat.fontFamily = '${c['chat_font_family'] ?? ''}';
  chat.codeFont = '${c['chat_code_font'] ?? ''}';
  chat.fallbackFont = '${c['chat_fallback_font'] ?? ''}';
  chat.fontWeight = n('chat_font_weight', 400);
  chat.boldWeight = n('chat_bold_weight', 600);
  chat.lineHeight = n('chat_line_height', 100) / 100;
  chat.letterSpacing = n('chat_letter_spacing', 0) / 10;
  chat.ligatures = c['chat_ligatures'] != false;
  chat.codeScale = n('chat_code_scale', 100) / 100;
  chat.width = n('chat_width', 760).toDouble();
  chat.para = n('chat_para', 100) / 100;
  chat.scheme = '${c['chat_scheme'] ?? ''}';
  chat.previewDark = schemes[chat.scheme]?.dark ??
      switch ('${c['chat_theme'] ?? 'system'}') { 'dark' => true, 'light' => false, _ => systemDark };
}
