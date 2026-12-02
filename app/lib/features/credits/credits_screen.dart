import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/widgets/reload_button.dart';
import '../../main.dart';
import 'licenses_screen.dart';

typedef TrackRow = Map<String, dynamic>;

/// 곡이 늘어도 따라오도록 출처를 tracks에서 바로 읽는다
Future<List<TrackRow>> loadTrackCredits() => supabase
    .from('tracks')
    .select('kind, title, artist, license, source_url')
    .order('title', ascending: true);

const _ccBy = 'https://creativecommons.org/licenses/by/4.0/';

class CreditsScreen extends StatefulWidget {
  const CreditsScreen({super.key, this.load});

  final Future<List<TrackRow>> Function()? load;

  @override
  State<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends State<CreditsScreen> {
  late Future<List<TrackRow>> _data = _load();

  Future<List<TrackRow>> _load() => (widget.load ?? loadTrackCredits)();

  Future<void> _open(String url) async {
    var ok = false;
    try {
      ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('열지 못했어요')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget head(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 4),
      child: Text(s, style: text.titleSmall),
    );
    Widget track(TrackRow r) {
      final url = r['source_url'] as String?;
      final license = r['license'] == 'CC BY' ? 'CC BY 4.0' : r['license'];
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        title: Text(r['title'] as String),
        subtitle: Text([?r['artist'] as String?, license].join(', ')),
        trailing: url == null ? null : const Icon(Icons.open_in_new, size: 20),
        onTap: url == null ? null : () => _open(url),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('출처')),
      // 가로 모드에서 구역 제목도 목록 항목처럼 화면 컷아웃을 피한다
      body: SafeArea(
        top: false,
        bottom: false,
        child: FutureBuilder(
          future: _data,
          builder: (context, snap) {
            // 음원 목록만 서버에서 온다. 실패해도 아래 "그 밖에"는 보인다.
            final failed =
                snap.hasError && snap.connectionState == ConnectionState.done;
            final rows = snap.hasError ? null : snap.data;
            final music = rows?.where((r) => r['kind'] == 'music') ?? const [];
            final ambient =
                rows?.where((r) => r['kind'] == 'ambient') ?? const [];
            return ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                if (failed)
                  ReloadButton(
                    onPressed: () => setState(() {
                      _data = _load();
                    }),
                  )
                else if (rows == null)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (music.isNotEmpty) ...[head('연주곡'), ...music.map(track)],
                if (ambient.isNotEmpty) ...[head('환경음'), ...ambient.map(track)],
                if (rows?.any((r) => r['license'] == 'CC BY') ?? false)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: const Text('CC BY 4.0 라이선스 원문'),
                    trailing: const Icon(Icons.open_in_new, size: 20),
                    onTap: () => _open(_ccBy),
                  ),
                head('그 밖에'),
                const ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 20),
                  title: Text('효과음'),
                  subtitle: Text('Page Turn 01, LilMati, CC0'),
                ),
                const ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: 20),
                  title: Text('도서 정보'),
                  subtitle: Text('예스24'),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  title: const Text('오픈소스 라이선스'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LicensesScreen(),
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
}
