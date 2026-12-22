import 'package:material_ui/material_ui.dart';

import 'quran_audio_catalogue.dart';
import 'quran_audio_downloads.dart';
import 'quran_models.dart';
import 'quran_repository.dart';
import 'quran_theme.dart';

/// شاشة التنزيلات: كل سورة منزّلة، حجمها، ومجموع المساحة، وحذف.
///
/// المساحة ظاهرة دائمًا، عشان التنزيلات متاخدش مساحة الجهاز من غير ما المستخدم
/// شايف.
class QuranDownloadsScreen extends StatelessWidget {
  const QuranDownloadsScreen({
    super.key,
    required this.downloads,
    required this.repository,
  });

  final QuranAudioDownloads downloads;
  final QuranRepository repository;

  /// يحوّل بايت لنص مقروء بالميجا.
  static String formatSize(int bytes) {
    if (bytes < 1024) return '${arabicNumber(bytes)} بايت';
    final double kb = bytes / 1024;
    if (kb < 1024) return '${arabicNumber(kb.round())} ك.ب';
    final double mb = kb / 1024;
    return '${arabicNumber(mb.toStringAsFixed(mb >= 10 ? 0 : 1))} م.ب';
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: kQuranBg,
        appBar: AppBar(
          backgroundColor: kQuranGreenDeep,
          foregroundColor: kQuranInk,
          title: const Text('التلاوات المنزّلة', style: TextStyle(fontSize: 17)),
        ),
        body: AnimatedBuilder(
          animation: downloads,
          builder: (BuildContext context, _) {
            final List<DownloadedRecitation> entries = downloads.entries;
            return Column(
              children: <Widget>[
                _TotalCard(totalBytes: downloads.totalBytes, count: entries.length),
                Expanded(
                  child: entries.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              'مفيش تلاوات منزّلة.\nمن شاشة القراءة اضغط تنزيل السورة عشان تسمعها بدون إنترنت.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: kQuranMuted, height: 1.8),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                          itemCount: entries.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext context, int index) {
                            final DownloadedRecitation entry = entries[index];
                            final String surahName =
                                repository.meta.surah(entry.surah).name;
                            final QuranReciter? reciter = reciterByCode(entry.reciterCode);
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: kQuranCard,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'سورة $surahName',
                                          style: const TextStyle(
                                            color: kQuranInk,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          reciter?.name ?? entry.reciterName,
                                          style: const TextStyle(
                                            color: kQuranMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          entry.hasTimings
                                              ? '${formatSize(entry.totalBytes)} · مع تتبع الآيات'
                                              : '${formatSize(entry.totalBytes)} · $kNoAyahTrackingLabel',
                                          style: const TextStyle(
                                            color: kQuranMuted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'حذف التنزيل',
                                    icon: const Icon(Icons.delete_outline, color: kQuranMuted),
                                    onPressed: () => _confirmDelete(
                                      context,
                                      reciter: reciter,
                                      entry: entry,
                                      surahName: surahName,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context, {
    required QuranReciter? reciter,
    required DownloadedRecitation entry,
    required String surahName,
  }) async {
    final QuranReciter? target = reciter;
    if (target == null) return;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: kQuranCard,
          title: Text('حذف سورة $surahName؟', style: const TextStyle(color: kQuranInk)),
          content: Text(
            'هيتحذف الصوت والتوقيت، ومساحة ${formatSize(entry.totalBytes)} هترجع للجهاز.',
            style: const TextStyle(color: kQuranMuted, height: 1.7),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('سيبها', style: TextStyle(color: kQuranMuted)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('احذف', style: TextStyle(color: kQuranGold)),
            ),
          ],
        ),
      ),
    );
    if (confirmed ?? false) {
      await downloads.delete(target, entry.surah);
    }
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.totalBytes, required this.count});

  final int totalBytes;
  final int count;

  @override
  Widget build(BuildContext context) {
    final double used = totalBytes / QuranAudioDownloads.capBytes;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kQuranCard,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.sd_storage_outlined, color: kQuranGold, size: 18),
              const SizedBox(width: 8),
              Text(
                'المساحة المستخدمة: ${QuranDownloadsScreen.formatSize(totalBytes)}',
                style: const TextStyle(color: kQuranInk, fontSize: 13),
              ),
              const Spacer(),
              Text(
                '${arabicNumber(count)} سورة',
                style: const TextStyle(color: kQuranMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: used.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: kQuranBg,
              valueColor: const AlwaysStoppedAnimation<Color>(kQuranGreen),
            ),
          ),
        ],
      ),
    );
  }
}
