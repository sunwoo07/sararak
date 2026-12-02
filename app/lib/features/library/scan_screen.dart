import 'package:geolocator/geolocator.dart' show Geolocator;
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
  bool _failed = false;
  Key _scanner = UniqueKey();

  // 설정에서 권한을 켜고 돌아오면 카메라를 새로 연다. 스캐너는 권한이 없으면 복귀를 무시한다.
  // 권한 창은 앱을 숨기지 않으므로 onShow만 보면 거부 직후 다시 묻는 반복이 없다.
  late final _life = AppLifecycleListener(
    onShow: () {
      if (_failed && mounted) {
        setState(() {
          _failed = false;
          _scanner = UniqueKey();
        });
      }
    },
  );

  @override
  void initState() {
    super.initState();
    _life;
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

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
        key: _scanner,
        onDetect: _onDetect,
        placeholderBuilder: (_) => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 16,
            children: [CircularProgressIndicator(), Text('카메라를 켜는 중이에요')],
          ),
        ),
        overlayBuilder: (context, _) => Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    '책 뒷면의 바코드를 비춰 주세요',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ),
        errorBuilder: (context, error) {
          _failed = true;
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('카메라를 쓸 수 없어요'),
                // 거부한 권한은 앱이 다시 물을 수 없어 설정에서 켜야 한다
                if (error.errorCode == MobileScannerErrorCode.permissionDenied)
                  FilledButton(
                    onPressed: Geolocator.openAppSettings,
                    child: const Text('설정에서 카메라 허용'),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('닫기'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
