import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// 패키지 이름 순으로, 패키지마다 라이선스 본문 묶음
Future<Map<String, List<LicenseEntry>>> loadLicenses() async {
  final m = <String, List<LicenseEntry>>{};
  await for (final e in LicenseRegistry.licenses) {
    for (final p in e.packages) {
      (m[p] ??= []).add(e);
    }
  }
  final keys = m.keys.toList()..sort();
  return {for (final k in keys) k: m[k]!};
}

/// Flutter LicensePage 대신 쓰는 한국어 라이선스 목록. 본문은 원문 그대로.
class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key, this.load = loadLicenses});

  final Future<Map<String, List<LicenseEntry>>> Function() load;

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  late final _data = widget.load();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('오픈소스 라이선스')),
    body: SafeArea(
      top: false,
      child: FutureBuilder(
        future: _data,
        builder: (context, snap) {
          final m = snap.data;
          if (m == null) {
            return snap.hasError
                ? const Center(child: Text('라이선스를 불러오지 못했어요'))
                : const Center(child: CircularProgressIndicator());
          }
          return ListView(
            children: [
              for (final MapEntry(:key, :value) in m.entries)
                ListTile(
                  title: Text(key),
                  subtitle: Text('라이선스 ${value.length}개'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _LicenseText(name: key, entries: value),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _LicenseText extends StatelessWidget {
  const _LicenseText({required this.name, required this.entries});

  final String name;
  final List<LicenseEntry> entries;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            for (final (i, e) in entries.indexed) ...[
              if (i > 0) const Divider(height: 32),
              for (final p in e.paragraphs)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: 8,
                    left: p.indent == LicenseParagraph.centeredIndent
                        ? 0
                        : 16.0 * p.indent,
                  ),
                  child: Text(
                    p.text,
                    style: style,
                    textAlign: p.indent == LicenseParagraph.centeredIndent
                        ? TextAlign.center
                        : TextAlign.start,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
