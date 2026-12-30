import 'package:flutter_test/flutter_test.dart';
import 'package:kintoun_settings/chat.dart';

void main() {
  test('uses the limit the AI reported for this model', () {
    const w = {'claude-a[1m]': 1000000, 'claude-b': 200000};
    expect(contextLimit(w, 'claude-a[1m]'), 1000000);
    expect(contextLimit(w, 'claude-a'), 1000000); // 紀錄檔裡的名字沒有 [1m]
    expect(contextLimit(w, 'claude-b'), 200000);
    expect(contextLimit(w, 'claude-c'), null); // 還不知道就不顯示，不要亂猜
  });
}
