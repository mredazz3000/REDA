import 'dart:async';
import 'dart:io';
import 'package:material_ui/material_ui.dart';

import 'package:path_provider/path_provider.dart';

import 'quran_audio_api.dart';
import 'quran_audio_catalogue.dart';
import 'quran_audio_controller.dart';
import 'quran_audio_downloads.dart';
import 'quran_audio_output.dart';
import 'quran_audio_service.dart';
import 'quran_downloads_screen.dart';
import 'quran_models.dart';
import 'quran_reader_screen.dart';
import 'quran_repository.dart';
import 'quran_search_screen.dart';
import 'quran_store.dart';
import 'quran_theme.dart';

/// مدخل القرآن الكريم: تصفّح بالسور والأجزاء والصفحات، بحث، وعلامات.
///
/// كل حاجة بتشتغل من ملفات مدمجة في التطبيق، فمفيش أي طلب شبكة.
class QuranHomeScreen extends StatefulWidget {
  const QuranHomeScreen({super.key});

  @override
  State<QuranHomeScreen> createState() => _QuranHomeScreenState();
}

class _QuranHomeScreenState extends State<QuranHomeScreen> {
  late Future<({QuranRepository repository, QuranStore store})> _future;

  QuranRepository? _repository;
  QuranAudioApi? _api;
  QuranAudioController? _audioController;
  QuranAudioDownloads? _downloads;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  /// يجهّز التلاوة: المصدر، مخرج الصوت، سجل التنزيلات، والقارئ المحفوظ.
  Future<void> _prepareAudio(QuranStore store) async {
    if (_audioController != null) return;
    final QuranAudioApi api = Mp3QuranApi();
    final QuranAudioDownloads downloads = QuranAudioDownloads(
      rootDirectory: await _downloadsDirectory(),
      api: api,
    );
    await downloads.load();
    final QuranAudioController controller = QuranAudioController(
      api: api,
      // لو خدمة الصوت اشتغلت، التلاوة بتكمل والشاشة مقفولة؛ غير كده تشغيل عادي.
      output: quranAudioHandler != null
          ? AudioServiceOutput(quranAudioHandler!)
          : JustAudioOutput(),
      downloads: downloads,
    );
    quranAudioHandler?.attach(controller);
    final QuranReciter? saved = reciterByCode(store.reciterCode);
    if (saved != null) controller.setReciter(saved);
    _api = api;
    _downloads = downloads;
    _audioController = controller;
    controller.addListener(_persistReciter);
  }

  void _persistReciter() {
    final QuranAudioController? controller = _audioController;
    if (controller == null) return;
    unawaited(QuranStore.instance().then(
      (QuranStore store) => store.setReciterCode(controller.reciter.code),
    ));
  }

  /// مجلد التلاوات المنزّلة داخل مساحة التطبيق.
  Future<Directory> _downloadsDirectory() async {
    final Directory base = await getApplicationSupportDirectory();
    return Directory('${base.path}/quran-audio');
  }

  Future<({QuranRepository repository, QuranStore store})> _load() async {
    final QuranRepository repository = await QuranRepository.load();
    _repository = repository;
    final QuranStore store = await QuranStore.instance();
    // الصوت إضافة على القراءة، مش شرط لها: لو تجهيز التلاوة فشل (مفيش مساحة
    // للتخزين مثلًا)، القراءة بتفضل شغالة بدون صوت.
    try {
      await _prepareAudio(store);
    } catch (_) {
      _audioController = null;
      _downloads = null;
    }
    return (repository: repository, store: store);
  }

  @override
  void dispose() {
    _audioController?.removeListener(_persistReciter);
    _audioController?.dispose();
    _api?.close();
    super.dispose();
  }

  void _retry() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: kQuranBg,
        appBar: AppBar(
          backgroundColor: kQuranGreenDeep,
          foregroundColor: kQuranInk,
          title: const Text('القرآن الكريم', style: TextStyle(fontSize: 18)),
          actions: <Widget>[
            if (_downloads != null && _audioController != null)
              Builder(
                builder: (BuildContext context) => IconButton(
                  tooltip: 'التلاوات المنزّلة',
                  icon: const Icon(Icons.download_done),
                  onPressed: () {
                    final QuranRepository? repository = _repository;
                    if (repository == null) return;
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => QuranDownloadsScreen(
                          downloads: _downloads!,
                          repository: repository,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
        body: FutureBuilder<({QuranRepository repository, QuranStore store})>(
          future: _future,
          builder: (
            BuildContext context,
            AsyncSnapshot<({QuranRepository repository, QuranStore store})> snapshot,
          ) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Text(
                        'مش قادر أفتح نص القرآن من ملفات التطبيق.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: kQuranInk),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: _retry,
                        child: const Text('حاول تاني', style: TextStyle(color: kQuranGold)),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator(color: kQuranGold));
            }
            return _QuranBody(
              repository: snapshot.data!.repository,
              store: snapshot.data!.store,
              audioController: _audioController,
              downloads: _downloads,
            );
          },
        ),
      ),
    );
  }
}

class _QuranBody extends StatelessWidget {
  const _QuranBody({
    required this.repository,
    required this.store,
    this.audioController,
    this.downloads,
  });

  final QuranRepository repository;
  final QuranStore store;
  final QuranAudioController? audioController;
  final QuranAudioDownloads? downloads;

  void _openSurah(BuildContext context, int surahNumber, {int initialAyah = 1}) {
    final SurahInfo surah = repository.meta.surah(surahNumber);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => QuranReaderScreen(
          repository: repository,
          store: store,
          ayahs: repository.ayahsOfSurah(surahNumber),
          title: 'سورة ${surah.name}',
          initialAyahIndex: initialAyah - 1,
          showSurahHeader: true,
          audioController: audioController,
          audioDownloads: downloads,
        ),
      ),
    );
  }

  void _openJuz(BuildContext context, int juz) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => QuranReaderScreen(
          repository: repository,
          store: store,
          ayahs: repository.ayahsOfJuz(juz),
          title: 'الجزء ${arabicNumber(juz)}',
          audioController: audioController,
          audioDownloads: downloads,
        ),
      ),
    );
  }

  void _openPage(BuildContext context, int page) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => QuranReaderScreen(
          repository: repository,
          store: store,
          ayahs: repository.ayahsOfPage(page),
          title: 'صفحة ${arabicNumber(page)}',
          audioController: audioController,
          audioDownloads: downloads,
        ),
      ),
    );
  }

  String _reference(int surah, int ayah) =>
      '${repository.meta.surah(surah).name} · ${arabicNumber(ayah)}';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Column(
        children: <Widget>[
          AnimatedBuilder(
            animation: store,
            builder: (BuildContext context, _) {
              final QuranPosition? lastRead = store.lastRead;
              if (lastRead == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openSurah(context, lastRead.surah, initialAyah: lastRead.ayah),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: <Color>[kQuranGreen, kQuranGreenDeep],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(Icons.play_circle_outline, color: Colors.white),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'كمّل قراءتك',
                                style: TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'سورة ${repository.meta.surah(lastRead.surah).name} · آية ${arabicNumber(lastRead.ayah)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: kQuranGold,
            labelColor: kQuranGold,
            unselectedLabelColor: kQuranMuted,
            tabs: const <Widget>[
              Tab(text: 'السور'),
              Tab(text: 'الأجزاء'),
              Tab(text: 'الصفحات'),
              Tab(text: 'بحث'),
              Tab(text: 'العلامات'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _SurahList(repository: repository, onTap: (int n) => _openSurah(context, n)),
                _JuzList(repository: repository, onTap: (int n) => _openJuz(context, n)),
                _PageList(repository: repository, onTap: (int n) => _openPage(context, n)),
                QuranSearchView(repository: repository, store: store),
                _BookmarksList(
                  repository: repository,
                  store: store,
                  onOpen: (QuranPosition position) =>
                      _openSurah(context, position.surah, initialAyah: position.ayah),
                  reference: _reference,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SurahList extends StatelessWidget {
  const _SurahList({required this.repository, required this.onTap});

  final QuranRepository repository;
  final void Function(int surahNumber) onTap;

  @override
  Widget build(BuildContext context) {
    final List<SurahInfo> surahs = repository.meta.surahs;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: surahs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (BuildContext context, int index) {
        final SurahInfo surah = surahs[index];
        return _QuranTile(
          leading: arabicNumber(surah.number),
          title: 'سورة ${surah.name}',
          subtitle:
              '${surah.isMeccan ? 'مكية' : 'مدنية'} · ${arabicNumber(surah.ayahCount)} آية · ${surah.transliteration}',
          onTap: () => onTap(surah.number),
        );
      },
    );
  }
}

class _JuzList extends StatelessWidget {
  const _JuzList({required this.repository, required this.onTap});

  final QuranRepository repository;
  final void Function(int juzNumber) onTap;

  @override
  Widget build(BuildContext context) {
    final List<JuzInfo> juzs = repository.meta.juzs;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: juzs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (BuildContext context, int index) {
        final JuzInfo juz = juzs[index];
        final String surahName = repository.meta.surah(juz.surah).name;
        return _QuranTile(
          leading: arabicNumber(juz.number),
          title: 'الجزء ${arabicNumber(juz.number)}',
          subtitle: 'يبدأ من $surahName · آية ${arabicNumber(juz.ayah)}',
          onTap: () => onTap(juz.number),
        );
      },
    );
  }
}

class _PageList extends StatelessWidget {
  const _PageList({required this.repository, required this.onTap});

  final QuranRepository repository;
  final void Function(int pageNumber) onTap;

  @override
  Widget build(BuildContext context) {
    final List<PageInfo> pages = repository.meta.pages;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: pages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (BuildContext context, int index) {
        final PageInfo page = pages[index];
        final String surahName = repository.meta.surah(page.surah).name;
        return _QuranTile(
          leading: arabicNumber(page.number),
          title: 'صفحة ${arabicNumber(page.number)}',
          subtitle: 'تبدأ من $surahName · آية ${arabicNumber(page.ayah)}',
          onTap: () => onTap(page.number),
        );
      },
    );
  }
}

class _BookmarksList extends StatelessWidget {
  const _BookmarksList({
    required this.repository,
    required this.store,
    required this.onOpen,
    required this.reference,
  });

  final QuranRepository repository;
  final QuranStore store;
  final void Function(QuranPosition position) onOpen;
  final String Function(int surah, int ayah) reference;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext context, _) {
        final List<QuranPosition> bookmarks = store.bookmarks;
        if (bookmarks.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'مفيش علامات لسه.\nافتح أي سورة واضغط علامة الحفظ تحت الآية.',
                textAlign: TextAlign.center,
                style: TextStyle(color: kQuranMuted, height: 1.8),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          itemCount: bookmarks.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (BuildContext context, int index) {
            final QuranPosition position = bookmarks[index];
            final Ayah? ayah = repository.ayah(position.surah, position.ayah);
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onOpen(position),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: kQuranCard,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            reference(position.surah, position.ayah),
                            style: const TextStyle(color: kQuranGold, fontSize: 12),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ayah?.text ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.rtl,
                            style: quranTextStyle(fontSize: 16, height: 2.0),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'إزالة العلامة',
                      icon: const Icon(Icons.bookmark_remove, color: kQuranMuted, size: 20),
                      onPressed: () => store.toggleBookmark(position.surah, position.ayah),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _QuranTile extends StatelessWidget {
  const _QuranTile({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String leading;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: kQuranCard,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: kQuranGreenDeep,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kQuranGold.withValues(alpha: 0.35)),
              ),
              child: Text(
                leading,
                style: const TextStyle(color: kQuranGold, fontSize: 12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      color: kQuranInk,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: kQuranMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left, color: kQuranMuted, size: 20),
          ],
        ),
      ),
    );
  }
}
