import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../main.dart';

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
      body: FutureBuilder(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => _data = _load()),
                child: const Text('다시 불러오기'),
              ),
            );
          }
          final rows = snap.data;
          if (rows == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final music = rows.where((r) => r['kind'] == 'music');
          final ambient = rows.where((r) => r['kind'] == 'ambient');
          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              if (music.isNotEmpty) ...[head('연주곡'), ...music.map(track)],
              if (ambient.isNotEmpty) ...[head('환경음'), ...ambient.map(track)],
              if (rows.any((r) => r['license'] == 'CC BY'))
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
                subtitle: Text('직접 합성, MIT'),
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
                onTap: () =>
                    showLicensePage(context: context, applicationName: '사라락'),
              ),
            ],
          );
        },
      ),
    );
  }
}
