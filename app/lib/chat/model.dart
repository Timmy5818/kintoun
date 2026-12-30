part of '../chat.dart';

// 聊天的資料：訊息、訊息裡的一段（文字、工具、權限詢問），以及整個聊天的狀態（ChatModel）

class Part {
  final String type; // text | tool | ask | image
  String text;
  final String id, name;
  final dynamic input;
  bool? ok;
  String? output;
  bool open = false;
  /// 權限詢問：編號與回答（null = 還沒回答）
  int askId = 0;
  String? answer;
  Part.text(this.text) : type = 'text', id = '', name = '', input = null;
  Part.ask(this.askId, this.name, this.input) : type = 'ask', text = '', id = '';
  Part.tool(this.id, this.name, this.input) : type = 'tool', text = '';
  Part.image(this.text) : type = 'image', id = '', name = '', input = null;
  factory Part.from(Map m) {
    if (m['type'] == 'tool') {
      return Part.tool('${m['id']}', '${m['name']}', m['input'])
        ..ok = m['ok'] as bool?
        ..output = m['output'] as String?;
    }
    if (m['type'] == 'image') return Part.image('${(m['source'] as Map?)?['data'] ?? ''}');
    return Part.text('${m['text'] ?? ''}');
  }

  /// 圖片（base64）；只解一次
  late final Uint8List bytes = base64Decode(text);
}

class Msg {
  final String role;
  final List<Part> parts;
  /// 這則訊息附的檔案（畫成卡片）
  final List<String> files;
  Msg(this.role, this.parts, [this.files = const []]);
}

class ChatModel extends ChangeNotifier {
  List<Map> sources = [];
  String? id;
  String source = 'local-claude';
  String sourceName = '本機 · Claude Code';
  String title = '';
  String cwd = '';
  String home = '';
  String search = '';
  bool claude = true;
  bool busy = false;
  /// 背景圖與角落的桌面寵物（設定視窗改的）
  String fontFamily = '', codeFont = '', fallbackFont = '', scheme = '';
  int fontWeight = 400, boldWeight = 600;
  /// 快速提問：點到外面就關閉、出現的位置、彈出動畫
  bool quickAutoClose = true, quickAnim = true;
  String quickPlace = 'pet';
  double lineHeight = 1, letterSpacing = 0, codeScale = 1, width = 760, para = 1;
  bool ligatures = true;
  /// 設定視窗的預覽用：聊天的深淺色可能跟設定視窗不一樣
  bool? previewDark;
  String? bg;
  double bgOpacity = .35, bgZoom = 1, bgX = 0, bgY = 0, bgBlur = 0;
  String bgFit = 'cover';
  bool pet = false;
  String petCorner = 'br';
  double petSize = 96;
  final petPaths = <String, String>{};
  final petAsked = <String>{};
  DateTime? doneAt;
  bool opened = false;
  /// 已經載入的第一則在整段對話裡的位置；0 = 全部載入了
  int start = 0;
  bool loadingOlder = false;
  final msgs = <Msg>[];
  /// 模型、思考強度、權限模式（null = Claude Code 預設）
  String? model, effort, mode;
  /// 斜線指令清單、實際用的模型（AI 啟動後才知道）
  List<String> commands = [];
  String realModel = '';
  /// 狀態列：上下文用量、這一輪開始時間／花的時間、Git 分支
  int? used;
  /// 對話中搜尋：關鍵字與找到的訊息
  String find = '';
  /// 開新對話時的選擇器：要用哪個 AI、在哪個專案位置
  bool picking = false;
  /// 輸入框放大（像 Gemini 那樣，長文好編輯）
  bool bigInput = false;
  /// 語音輸入中；開始時輸入框原本的字
  bool listening = false;
  /// 來自設定：深淺色（system／light／dark）、文字大小、送出鍵、語音語言、快捷鍵
  String theme = 'system', sendKey = 'enter', speechLang = '', hotkey = '';
  double font = 14;
  /// 辨識出來的字（邊說邊更新）
  final heard = ValueNotifier<String?>(null);
  List<Msg> found = [];
  DateTime? turnStart;
  int? turnMs;
  String branch = '';
  Timer? ticker;
  /// 正在朗讀的訊息
  Msg? speaking;
  /// Flutter 畫的側欄（Windows）
  List<Map> side = [];
  bool sideHidden = false;
  /// 正在跑的對話（來源/編號）：側欄右邊轉圈圈
  Set<String> running = {};
  /// 也開在命令列的對話：兩邊的內容不會同步，輸入框下面用紅字提醒
  Set<String> elsewhere = {};
  /// 每個模型的上下文上限
  Map windows = {};
  /// 目前這段對話正在跑：這個視窗在回答，或在別的地方跑（終端機、另一個視窗）
  bool get working => busy || running.contains(id);
  final collapsed = <String>{};
  /// Git 面板
  bool gitOpen = false;
  Map git = {};
  String? gitDiff, gitPath;
  bool gitBusy = false;
  /// 要一起送出的附件（檔案路徑）
  final files = <String>[];
  /// 下面輸入框要填的字（編輯舊訊息時用）
  final draft = ValueNotifier<String?>(null);
  /// 要把游標放到輸入框（打開對話、開新對話時）；不用 autofocus，免得畫面重建時搶走搜尋框的焦點
  final wantFocus = ValueNotifier<int>(0);
  final toast = ValueNotifier<String?>(null);

  void notify() {
    notifyListeners();
    chatMenu();
  }
}

final chat = ChatModel();

String _base(String p) {
  final s = p.split(RegExp(r'[\\/]')).where((x) => x.isNotEmpty).toList();
  return s.isEmpty ? p : s.last;
}

String _when(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days <= 0) return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  if (days == 1) return tr('昨天');
  if (days < 7) return tr('星期${'一二三四五六日'[d.weekday - 1]}');
  return i18n.monthDay(d.month, d.day);
}
