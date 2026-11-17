import 'package:flutter_test/flutter_test.dart';
import 'package:sararak/features/library/scan_screen.dart';

void main() {
  test('isbnFromBarcode', () {
    expect(isbnFromBarcode('9788936434120'), '9788936434120');
    expect(isbnFromBarcode('9788936434121'), isNull); // 체크 숫자 틀림
    expect(isbnFromBarcode('8936434121'), isNull); // ISBN10
    expect(isbnFromBarcode('8801234567893'), isNull); // 978/979 아님
    expect(isbnFromBarcode(null), isNull);
  });
}
