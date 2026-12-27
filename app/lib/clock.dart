// 畫面的計時：macOS 上聊天視窗和快速提問，引擎給的每一格時間有時會卡住不動（一直是同一個時間），
// 動畫（按鈕的玻璃果凍、轉圈、淡入）全部停在第一格，而且引擎會不等螢幕刷新一直重畫（一秒 300、400 格）。
// 這裡盯著引擎給的時間：連續好幾格都一樣（或動畫中一直慢於每秒 50 格）才接手，改用自己的碼錶當時間，並把重畫限制在每秒 120 格以內。
// 時間正常的視窗（設定視窗、Windows）完全照引擎的走，不會被限速。
import 'dart:async';
import 'package:material_ui/material_ui.dart';

class ClockBinding extends WidgetsFlutterBinding {
  static final _sw = Stopwatch()..start();
  static const _gap = Duration(microseconds: 8333); // 接手後最多 120 格／秒
  static bool _made = false;

  Duration? _lastRaw;
  int _same = 0, _slow = 0;
  /// 引擎的時間卡住了，改用碼錶
  bool _stuck = false;
  static bool get stuck => (WidgetsBinding.instance as ClockBinding?)?._stuck ?? false;
  /// 接手時讓時間接得上（碼錶＋這個＝原本引擎的時間軸）
  Duration _offset = Duration.zero;
  Duration _lastBegin = Duration.zero;
  bool _waiting = false;

  /// 取代 WidgetsFlutterBinding.ensureInitialized()
  static WidgetsBinding ensureInitialized() {
    if (!_made) {
      _made = true;
      ClockBinding();
    }
    return WidgetsBinding.instance;
  }

  void _takeOver(Duration raw) {
    _stuck = true;
    _offset = raw - _sw.elapsed;
  }

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    if (!_stuck && rawTimeStamp != null) {
      final last = _lastRaw;
      final dt = last == null ? Duration.zero : rawTimeStamp - last;
      if (dt == Duration.zero) {
        // 啟動時有幾格時間本來就一樣（暖機、強迫重畫），要連續很多格才算卡住
        if (++_same >= 30) _takeOver(rawTimeStamp);
      } else {
        _same = 0;
        // 動畫進行中（兩格相隔不到 0.1 秒）卻一直慢於每秒 50 格：引擎的螢幕同步不對（有些電腦一秒只給 30 多格）
        if (dt > const Duration(milliseconds: 20) && dt < const Duration(milliseconds: 100)) {
          if (++_slow >= 30) _takeOver(rawTimeStamp);
        } else {
          _slow = 0;
        }
      }
      _lastRaw = rawTimeStamp;
    }
    if (!_stuck) return super.handleBeginFrame(rawTimeStamp);
    _lastBegin = _sw.elapsed;
    super.handleBeginFrame(_lastBegin + _offset);
  }

  @override
  void scheduleFrame() {
    if (!_stuck) return super.scheduleFrame();
    if (_waiting) return;
    final since = _sw.elapsed - _lastBegin;
    if (since >= _gap) return super.scheduleFrame();
    // 上一格才剛畫：等一下再畫，不要一秒畫幾百格
    _waiting = true;
    Timer(_gap - since, () {
      _waiting = false;
      super.scheduleFrame();
    });
  }
}
