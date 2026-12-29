// macOS 上方的選單列：在這裡組好（文字先翻譯），交給 Swift 建成系統選單。
// role 是系統本來就有的動作（拷貝、最小化…），其他的 id 點了會送回來給畫面處理。
import 'i18n.dart';

typedef MenuSpec = List<Map<String, dynamic>>;

Map<String, dynamic> mi(String id, String title, {String key = '', List<String> mods = const ['cmd'], bool enabled = true, bool on = false}) =>
    {'id': id, 'title': tr(title), 'key': key, 'mods': mods, 'enabled': enabled, 'on': on};

Map<String, dynamic> role(String r, String title, {String key = '', List<String> mods = const ['cmd']}) =>
    {'role': r, 'title': tr(title), 'key': key, 'mods': mods};

const Map<String, dynamic> sepItem = {'sep': true};

/// 第一個選單（App 名稱那個）
Map<String, dynamic> appMenu({required String quitTitle, bool settings = true}) => {
      'title': tr('Kumohane AI'),
      'items': [
        role('about', '關於 Kumohane AI'),
        sepItem,
        if (settings) mi('settings', '設定…', key: ','),
        if (settings) sepItem,
        role('hide', '隱藏 Kumohane AI', key: 'h'),
        role('hideOthers', '隱藏其他', key: 'h', mods: ['cmd', 'opt']),
        role('showAll', '全部顯示'),
        sepItem,
        role('terminate', quitTitle, key: 'q'),
        mi('quitAll', '結束 Kumohane AI（包含桌面寵物）'),
      ],
    };

Map<String, dynamic> editMenu(List<Map<String, dynamic>> extra) => {
      'title': tr('編輯'),
      'items': [
        role('undo', '還原', key: 'z'),
        role('redo', '重做', key: 'z', mods: ['cmd', 'shift']),
        sepItem,
        role('cut', '剪下', key: 'x'),
        role('copy', '拷貝', key: 'c'),
        role('paste', '貼上', key: 'v'),
        role('selectAll', '全選', key: 'a'),
        if (extra.isNotEmpty) sepItem,
        ...extra,
      ],
    };

Map<String, dynamic> windowMenu() => {
      'title': tr('視窗'),
      'role': 'window',
      'items': [
        role('minimize', '最小化', key: 'm'),
        role('zoom', '縮放'),
        sepItem,
        role('front', '將此程式的所有視窗移至最前'),
      ],
    };

Map<String, dynamic> helpMenu() => {
      'title': tr('說明'),
      'role': 'help',
      'items': [
        mi('help', 'Kumohane AI 說明'),
        mi('issue', '回報問題…'),
        mi('releases', '查看新版本'),
      ],
    };

const repoUrl = 'https://github.com/Timmy5818/kumohane-ai';

/// 說明選單的網址；不是說明選單的回傳 null
String? helpUrl(String id) => switch (id) {
      'help' => '$repoUrl#readme',
      'issue' => '$repoUrl/issues',
      'releases' => '$repoUrl/releases',
      _ => null,
    };
