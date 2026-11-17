import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// 13자리 ISBN(978/979)이고 체크 숫자가 맞을 때만 그 값을 돌려준다
String? isbnFromBarcode(String? raw) {
  if (raw == null || !RegExp(r'^97[89]\d{10}$').hasMatch(raw)) return null;
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    sum += int.parse(raw[i]) * (i.isEven ? 1 : 3);
  }
  return (10 - sum % 10) % 10 == int.parse(raw[12]) ? raw : null;
}

/// 책 뒷면 바코드를 비춰 ISBN을 pop으로 돌려준다
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool _done = false; // onDetect는 연달아 불리므로 한 번만 pop

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final b in capture.barcodes) {
      final isbn = isbnFromBarcode(b.rawValue);
      if (isbn != null) {
        _done = true;
        Navigator.of(context).pop(isbn);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('바코드 스캔')),
      body: MobileScanner(
        onDetect: _onDetect,
        errorBuilder: (context, error) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('카메라를 쓸 수 없어요'),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('닫기'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
