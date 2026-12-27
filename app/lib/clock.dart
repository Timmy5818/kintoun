// 畫面的計時：macOS 上聊天視窗和快速提問拿到的每一格時間會卡住不動（一直是同一個時間），
// 動畫（按鈕的玻璃果凍、轉圈、淡入）全部停在第一格，而且引擎會不等螢幕刷新一直重畫（一秒 300、400 格）。
// 這裡改用自己的碼錶當每一格的時間，並把重畫限制在每秒 120 格以內。設定視窗原本就正常，用了也不影響。
import 'dart:async';
import 'package:material_ui/material_ui.dart';

class ClockBinding extends WidgetsFlutterBinding {
  static final _sw = Stopwatch()..start();
  static const _gap = Duration(microseconds: 8333); // 120 格／秒
  Duration _lastBegin = Duration.zero;
  bool _waiting = false;

  /// 取代 WidgetsFlutterBinding.ensureInitialized()
  static bool _made = false;
  static WidgetsBinding ensureInitialized() {
    if (!_made) {
      _made = true;
      ClockBinding();
    }
    return WidgetsBinding.instance;
  }

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    _lastBegin = _sw.elapsed;
    super.handleBeginFrame(_lastBegin);
  }

  @override
  void scheduleFrame() {
    if (_waiting) return;
    final since = _sw.elapsed - _lastBegin;
    if (since >= _gap) return super.scheduleFrame();
    // 上一格才剛畫：等一下再畫（螢幕同步正常時不會走到這裡）
    _waiting = true;
    Timer(_gap - since, () {
      _waiting = false;
      super.scheduleFrame();
    });
  }
}
