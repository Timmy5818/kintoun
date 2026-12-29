// 翻譯：畫面上的原文是繁體中文，依選擇的語言換掉。
// 字典在 assets/i18n.json：左邊中文原文，右邊依 [langs] 的順序排的譯文。有數字或名稱的放 rules。
// 新增文字時每種語言都要補；漏掉的會先用英文，英文也沒有才顯示中文，並記在 missing。
import 'dart:convert';
import 'package:flutter/services.dart';

/// 除了繁體中文以外的語言，順序跟 i18n.json 裡每一列的譯文一樣
const langs = ['ja', 'en', 'ko', 'cn', 'es', 'ar', 'th', 'vi', 'id', 'ms', 'fil', 'km', 'my', 'hi', 'fr', 'bn', 'pt', 'ru', 'ur', 'de'];

/// 語言選單：代碼、用那個語言寫的名字
const langNames = [
  ('zh', '繁體中文'),
  ('cn', '简体中文'),
  ('ja', '日本語'),
  ('ko', '한국어'),
  ('en', 'English'),
  ('es', 'Español'),
  ('fr', 'Français'),
  ('de', 'Deutsch'),
  ('pt', 'Português'),
  ('ru', 'Русский'),
  ('vi', 'Tiếng Việt'),
  ('id', 'Bahasa Indonesia'),
  ('ms', 'Bahasa Melayu'),
  ('fil', 'Filipino'),
  ('th', 'ไทย'),
  ('km', 'ខ្មែរ'),
  ('my', 'မြန်မာ'),
  ('hi', 'हिन्दी'),
  ('bn', 'বাংলা'),
  ('ar', 'العربية'),
  ('ur', 'اردو'),
];

String lang = 'zh';
final missing = <String>{};
Map<String, List<String>> _dict = {};
List<(RegExp, List<String>)> _rules = [];
final _cjk = RegExp(r'[　-鿿＀-￯]');

/// 阿拉伯文、烏爾都文是從右到左
bool get rtl => const {'ar', 'ur'}.contains(lang);

Future<void> loadI18n() async {
  final j = jsonDecode(await rootBundle.loadString('assets/i18n.json'));
  _dict = {for (final e in (j['dict'] as Map).entries) e.key as String: List<String>.from(e.value)};
  _rules = [for (final r in j['rules']) (RegExp(r[0]), List<String>.from(r).sublist(1))];
}

String? _pick(List<String> row, int i) {
  final v = i < row.length ? row[i] : '';
  if (v.isNotEmpty) return v;
  return row.length > 1 && row[1].isNotEmpty ? row[1] : null; // 還沒翻的先用英文
}

/// 翻譯一段文字。使用者取的名字不要經過這裡。
String tr(String s) {
  if (lang == 'zh') return s;
  final t = s.trim();
  if (t.isEmpty || !_cjk.hasMatch(t)) return s;
  final i = langs.indexOf(lang).clamp(0, langs.length - 1);
  final row = _dict[t];
  String? v = row == null ? null : _pick(row, i);
  if (v == null) {
    for (final (re, out) in _rules) {
      final m = re.firstMatch(t);
      if (m != null) {
        final tpl = _pick(out, i);
        if (tpl == null) break;
        v = tpl.replaceAllMapped(RegExp(r'\$(\d)'), (x) => tr(m.group(int.parse(x[1]!)) ?? ''));
        break;
      }
    }
  }
  if (v == null && t.contains('、')) {
    final p = t.split('、').map((x) => (x, tr(x))).toList();
    if (p.every((e) => e.$1 != e.$2 || _dict.containsKey(e.$1))) {
      v = p.map((e) => e.$2).join(sep);
    }
  }
  if (v == null) {
    missing.add(t);
    return s;
  }
  return s.replaceFirst(t, v);
}

/// 這個語言要不要在字跟字中間放空白（中日文不用）
bool get spaced => !const {'zh', 'cn', 'ja'}.contains(lang);

/// 清單的分隔符號與冒號
String get sep => switch (lang) { 'zh' || 'cn' || 'ja' => '、', 'ar' || 'ur' => '، ', 'my' => '၊ ', _ => ', ' };
String get colon => !spaced ? '：' : lang == 'fr' ? '\u00a0: ' : ': ';
String get semi => !spaced ? '；' : lang == 'fr' ? '\u00a0; ' : '; ';

/// 月日（聊天清單用）
String monthDay(int m, int d) => switch (lang) {
      'zh' || 'cn' || 'ja' => '$m月$d日',
      'ko' => '$m월 $d일',
      'en' || 'fil' => '$m/$d',
      'de' => '$d.$m.',
      'ru' => '$d.$m',
      _ => '$d/$m',
    };
