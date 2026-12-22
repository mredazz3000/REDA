import 'package:material_ui/material_ui.dart';

import '../app/connection_guard.dart';
import '../app/widgets/mobile_data_prompt.dart';
import 'quran_audio_catalogue.dart';
import 'quran_audio_controller.dart';
import 'quran_audio_downloads.dart';
import 'quran_downloads_screen.dart' show QuranDownloadsScreen;
import 'quran_models.dart';
import 'quran_repository.dart';
import 'quran_theme.dart';

/// شريط التشغيل أسفل شاشة القراءة.
///
/// فيه: القارئ، تشغيل/إيقاف، تنزيل السورة، التقدّم، وحالة التتبّع.
/// ولما التلاوة مفيهاش توقيت، بيكتب «بدون تتبع آية» بنفس كلمات تطبيق رضا القديم.
class QuranAudioBar extends StatelessWidget {
  const QuranAudioBar({
    super.key,
    required this.controller,
    required this.downloads,
    required this.repository,
    required this.surah,
    required this.onPickReciter,
    required this.onOpenDownloads,
  });

  final QuranAudioController controller;
  final QuranAudioDownloads downloads;
  final QuranRepository repository;
  final int surah;
  final VoidCallback onPickReciter;
  final VoidCallback onOpenDownloads;

  /// طلب تنزيل التلاوة. لو الاتصال مش واي فاي، مفيش تنزيل غير بعد ما المستخدم
  /// يوافق على البيانات بنفسه، وحجم السورة بيتقال قبل ما يوافق.
  Future<void> _startDownload(BuildContext context) async {
    final QuranReciter reciter = controller.reciter;
    final DownloadStart start = await downloads.requestDownload(reciter, surah);
    if (start != DownloadStart.needsWifi || !context.mounted) return;

    final int? bytes = await downloads.estimatedBytesFor(reciter, surah);
    if (!context.mounted) return;
    final String size = bytes == null
        ? 'وحجمها بيظهر في شاشة التنزيلات'
        : 'وحجمها حوالي ${QuranDownloadsScreen.formatSize(bytes)}';
    final bool onMobileData = await confirmDownloadOnMobileData(
      context,
      rtl: true,
      headline: 'التلاوة محتاجة واي فاي',
      details: 'سورة ${repository.meta.surah(surah).name} $size',
      backgroundColor: kQuranCard,
      titleColor: kQuranInk,
      bodyColor: kQuranMuted,
      confirmColor: kQuranGold,
      cancelColor: kQuranMuted,
    );
    if (!context.mounted) return;
    if (onMobileData) {
      await downloads.downloadOnMobileData(reciter, surah);
    } else {
      downloads.declineDownload(reciter, surah);
    }
  }

  /// إجمالي مدة السورة من آخر توقيت آية، لو التوقيت متاح.
  int? get _totalMs {
    final int? lastEnd = controller.lastTimingEndMs;
    return lastEnd;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[controller, downloads]),
      builder: (BuildContext context, _) {
        final QuranReciter reciter = controller.reciter;
        final DownloadStatus status = downloads.statusOf(reciter, surah);
        final bool isPlaying = controller.isPlaying;
        final int? total = _totalMs;
        final double progress = total == null || total <= 0
            ? 0
            : (controller.positionMs / total).clamp(0.0, 1.0);

        return Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: kQuranCard,
            border: Border(
              top: BorderSide(color: kQuranGold.withValues(alpha: 0.18)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onPickReciter,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                reciter.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: kQuranInk,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.expand_more, color: kQuranGold, size: 16),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (controller.isPlayingLocal)
                      const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(Icons.offline_pin_outlined, color: kQuranGreen, size: 16),
                      ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'التنزيلات',
                      onPressed: onOpenDownloads,
                      icon: const Icon(Icons.download_done, color: kQuranMuted, size: 20),
                    ),
                    _DownloadButton(
                      status: status,
                      onDownload: () => _startDownload(context),
                      onDelete: () => downloads.delete(reciter, surah),
                    ),
                    IconButton(
                      tooltip: isPlaying ? 'إيقاف مؤقت' : 'تشغيل',
                      onPressed: controller.togglePlay,
                      icon: Icon(
                        isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
                        color: kQuranGold,
                        size: 34,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: kQuranBg,
                    valueColor: const AlwaysStoppedAnimation<Color>(kQuranGold),
                  ),
                ),
                const SizedBox(height: 6),
                if (downloads.noticeOf(reciter, surah) != null) ...<Widget>[
                  Text(
                    downloads.noticeOf(reciter, surah)!,
                    style: const TextStyle(color: kQuranMuted, fontSize: 11, height: 1.6),
                  ),
                  const SizedBox(height: 4),
                ],
                Row(
                  children: <Widget>[
                    if (controller.status == RecitationPlaybackStatus.error)
                      Expanded(
                        child: Text(
                          controller.error ?? 'مش قادر أشغّل التلاوة.',
                          style: const TextStyle(color: kQuranMuted, fontSize: 11),
                        ),
                      )
                    else if (controller.hasTimings)
                      Expanded(
                        child: Text(
                          controller.isWordLevel
                              ? 'تتبع كلمة بكلمة · التوقيت من mp3quran.net (محسوب آليًا وممكن يغلط)'
                              : 'تتبع الآيات · التوقيت من mp3quran.net',
                          style: const TextStyle(color: kQuranMuted, fontSize: 11),
                        ),
                      )
                    else
                      Expanded(
                        child: Text(
                          'بدون تتبع آية · الصوت من mp3quran.net',
                          style: const TextStyle(color: kQuranMuted, fontSize: 11),
                        ),
                      ),
                    Text(
                      '${arabicNumber((controller.positionMs / 1000).round())} ث',
                      style: const TextStyle(color: kQuranMuted, fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DownloadButton extends StatelessWidget {
  const _DownloadButton({
    required this.status,
    required this.onDownload,
    required this.onDelete,
  });

  final DownloadStatus status;
  final Future<void> Function() onDownload;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case DownloadStatus.downloading:
        return const Padding(
          padding: EdgeInsets.all(10),
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: kQuranGold),
          ),
        );
      case DownloadStatus.ready:
        return IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'حذف التنزيل',
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline, color: kQuranGreen, size: 20),
        );
      case DownloadStatus.failed:
      case DownloadStatus.none:
        return IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'تنزيل السورة للاستماع بدون إنترنت',
          onPressed: onDownload,
          icon: Icon(
            status == DownloadStatus.failed ? Icons.refresh : Icons.download_outlined,
            color: kQuranMuted,
            size: 20,
          ),
        );
    }
  }
}
