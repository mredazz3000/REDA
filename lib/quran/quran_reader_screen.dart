import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import 'quran_audio_bar.dart';
import 'quran_audio_catalogue.dart';
import 'quran_audio_controller.dart';
import 'quran_audio_downloads.dart';
import 'quran_downloads_screen.dart';
import 'quran_models.dart';
import 'quran_reciter_sheet.dart';
import 'quran_repository.dart';
import 'quran_store.dart';
import 'quran_theme.dart';
import 'quran_timings.dart';

/// شاشة قراءة: بتعرض قائمة آيات (سورة، جزء، صفحة، أو نتائج بحث)
/// وبتسجّل آخر موضع قراءة أوتوماتيك.
class QuranReaderScreen extends StatefulWidget {
  const QuranReaderScreen({
    super.key,
    required this.repository,
    required this.store,
    required this.ayahs,
    required this.title,
    this.initialAyahIndex = 0,
    this.showSurahHeader = false,
    this.audioController,
    this.audioDownloads,
  });

  final QuranRepository repository;
  final QuranStore store;
  final List<Ayah> ayahs;
  final String title;

  /// ترتيب الآية داخل القائمة اللي بتُعرض (يبدأ من صفر).
  final int initialAyahIndex;
  final bool showSurahHeader;

  /// مشغّل التلاوة. لو null، الشاشة بتفضل شاشة قراءة بس بدون صوت.
  final QuranAudioController? audioController;

  /// سجل التنزيلات، بيُستخدم في شريط التشغيل وشاشة التنزيلات.
  final QuranAudioDownloads? audioDownloads;

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  final ItemScrollController _scrollController = ItemScrollController();
  final ItemPositionsListener _positionsListener = ItemPositionsListener.create();
  Timer? _saveTimer;

  int get _headerOffset => widget.showSurahHeader ? 1 : 0;

  /// آخر آية اتظللت، عشان نمرّر ليها مرة واحدة عند التغيير.
  int? _lastHighlightedAyah;

  @override
  void initState() {
    super.initState();
    _positionsListener.itemPositions.addListener(_onScroll);
    widget.audioController?.addListener(_onAudioUpdate);
    if (widget.initialAyahIndex > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToInitial());
    }
  }

  /// التلاوة بتمشي مع النص: لما الآية اللي بتتسمع تتغيّر، الشاشة بتمشي معاها.
  void _onAudioUpdate() {
    final QuranAudioController? controller = widget.audioController;
    if (controller == null || !mounted) return;
    final int? ayah = controller.highlight.ayah;
    if (ayah == null || ayah == _lastHighlightedAyah) return;
    _lastHighlightedAyah = ayah;
    final int index = ayah - 1 + _headerOffset;
    if (!_scrollController.isAttached) return;
    if (index < 0 || index >= widget.ayahs.length + _headerOffset) return;
    _scrollController.scrollTo(
      index: index,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOut,
      alignment: 0.15,
    );
  }

  void _jumpToInitial() {
    if (!_scrollController.isAttached) return;
    _scrollController.jumpTo(index: widget.initialAyahIndex + _headerOffset);
  }

  @override
  void dispose() {
    widget.audioController?.removeListener(_onAudioUpdate);
    _positionsListener.itemPositions.removeListener(_onScroll);
    _saveTimer?.cancel();
    super.dispose();
  }

  void _onScroll() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), _savePosition);
  }

  /// بيحفظ أول آية ظاهرة على الشاشة كآخر موضع قراءة.
  void _savePosition() {
    final Iterable<ItemPosition> positions = _positionsListener.itemPositions.value;
    if (positions.isEmpty) return;
    final Iterable<ItemPosition> visible =
        positions.where((ItemPosition p) => p.itemTrailingEdge > 0);
    if (visible.isEmpty) return;
    int firstIndex = visible.first.index;
    for (final ItemPosition p in visible) {
      if (p.index < firstIndex) firstIndex = p.index;
    }
    final int ayahIndex = firstIndex - _headerOffset;
    if (ayahIndex < 0 || ayahIndex >= widget.ayahs.length) return;
    final Ayah ayah = widget.ayahs[ayahIndex];
    widget.store.setLastRead(ayah.surah, ayah.number);
  }

  Future<void> _playFrom(Ayah ayah) async {
    final QuranAudioController? controller = widget.audioController;
    if (controller == null) return;
    if (controller.surah != ayah.surah) {
      await controller.startSurah(
        surah: ayah.surah,
        ayahs: widget.repository.ayahsOfSurah(ayah.surah),
        startAyah: ayah.number,
      );
      return;
    }
    await controller.seekToAyah(ayah.number);
  }

  Future<void> _pickReciter(QuranAudioController controller) async {
    final QuranReciter? picked = await showReciterSheet(
      context,
      selected: controller.reciter,
    );
    if (picked == null || !mounted) return;
    controller.setReciter(picked);
    await controller.startSurah(
      surah: widget.ayahs.first.surah,
      ayahs: widget.repository.ayahsOfSurah(widget.ayahs.first.surah),
    );
  }

  void _openDownloads(QuranAudioController controller) {
    final QuranAudioDownloads? downloads = widget.audioDownloads;
    if (downloads == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => QuranDownloadsScreen(
          downloads: downloads,
          repository: widget.repository,
        ),
      ),
    );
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
          title: Text(widget.title, style: const TextStyle(fontSize: 17)),
          actions: <Widget>[
            AnimatedBuilder(
              animation: widget.store,
              builder: (BuildContext context, _) => Row(
                children: <Widget>[
                  IconButton(
                    tooltip: 'تصغير الخط',
                    icon: const Icon(Icons.text_decrease),
                    onPressed: widget.store.fontSize > QuranStore.minFontSize
                        ? () => widget.store.decreaseFontSize()
                        : null,
                  ),
                  IconButton(
                    tooltip: 'تكبير الخط',
                    icon: const Icon(Icons.text_increase),
                    onPressed: widget.store.fontSize < QuranStore.maxFontSize
                        ? () => widget.store.increaseFontSize()
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
        body: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[
            widget.store,
            if (widget.audioController != null) widget.audioController!,
          ]),
          builder: (BuildContext context, _) {
            final QuranAudioController? controller = widget.audioController;
            final RecitationHighlight highlight =
                controller?.highlight ?? RecitationHighlight.none;
            return Column(
              children: <Widget>[
                Expanded(
                  child: ScrollablePositionedList.builder(
                    itemCount: widget.ayahs.length + _headerOffset,
                    itemScrollController: _scrollController,
                    itemPositionsListener: _positionsListener,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemBuilder: (BuildContext context, int itemIndex) {
                      if (_headerOffset == 1 && itemIndex == 0) {
                        return _SurahHeader(
                          surah: widget.repository.meta.surah(widget.ayahs.first.surah),
                        );
                      }
                      final Ayah ayah = widget.ayahs[itemIndex - _headerOffset];
                      return _AyahTile(
                        ayah: ayah,
                        store: widget.store,
                        repository: widget.repository,
                        fontSize: widget.store.fontSize,
                        isReciting: highlight.ayah == ayah.number,
                        wordRanges: highlight.ayah == ayah.number
                            ? highlight.wordRanges
                            : const <({int start, int endExclusive})>[],
                        onTapPlay: controller == null
                            ? null
                            : () => _playFrom(ayah),
                      );
                    },
                  ),
                ),
                if (controller != null && widget.audioDownloads != null)
                  QuranAudioBar(
                    controller: controller,
                    downloads: widget.audioDownloads!,
                    repository: widget.repository,
                    surah: widget.ayahs.first.surah,
                    onPickReciter: () => _pickReciter(controller),
                    onOpenDownloads: () => _openDownloads(controller),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({required this.surah});

  final SurahInfo surah;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[kQuranGreen, kQuranGreenDeep],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: <Widget>[
          Text(
            'سورة ${surah.name}',
            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            '${arabicNumber(surah.ayahCount)} آية · ${surah.isMeccan ? 'مكية' : 'مدنية'} · ${surah.transliteration}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _AyahTile extends StatelessWidget {
  const _AyahTile({
    required this.ayah,
    required this.store,
    required this.repository,
    required this.fontSize,
    this.isReciting = false,
    this.wordRanges = const <({int start, int endExclusive})>[],
    this.onTapPlay,
  });

  final Ayah ayah;
  final QuranStore store;
  final QuranRepository repository;
  final double fontSize;

  /// هل الآية دي هي اللي بتتسمع دلوقتي.
  final bool isReciting;

  /// الكلمات المظللة داخل الآية، من التوقيت الحقيقي. فاضية = تظليل آية بس.
  final List<({int start, int endExclusive})> wordRanges;

  /// تشغيل السورة من الآية دي.
  final VoidCallback? onTapPlay;

  /// لون التظليل: خلفية ذهبية خفيفة على الآية أو الكلمة اللي بتتسمع.
  static final Color _highlightColor = kQuranGold.withValues(alpha: 0.22);

  /// يبني نص الآية، ولو فيه كلمات مظللة بيقسمها كلمة كلمة.
  List<InlineSpan> _spans() {
    final TextStyle base = TextStyle(color: kQuranInk, fontSize: fontSize, height: 2.1);
    if (wordRanges.isEmpty) {
      return <InlineSpan>[
        TextSpan(
          text: '${ayah.text} ',
          style: isReciting ? base.copyWith(backgroundColor: _highlightColor) : base,
        ),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: AyahNumberBadge(label: arabicNumber(ayah.number)),
        ),
      ];
    }

    final List<String> words = ayah.text.split(' ');
    final Set<int> highlighted = <int>{};
    for (final ({int start, int endExclusive}) range in wordRanges) {
      for (int i = range.start; i < range.endExclusive; i++) {
        highlighted.add(i);
      }
    }
    final TextStyle lit = base.copyWith(
      backgroundColor: _highlightColor,
      fontWeight: FontWeight.w600,
    );

    return <InlineSpan>[
      for (int i = 0; i < words.length; i++)
        TextSpan(text: '${words[i]} ', style: highlighted.contains(i) ? lit : base),
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: AyahNumberBadge(label: arabicNumber(ayah.number)),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bool bookmarked = store.isBookmarked(ayah.surah, ayah.number);
    final String surahName = repository.meta.surah(ayah.surah).name;

    return Container(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x1FFFFFFF))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text.rich(
            TextSpan(children: _spans()),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.start,
            style: TextStyle(color: kQuranInk, fontSize: fontSize, height: 2.1),
          ),
          Row(
            children: <Widget>[
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: bookmarked ? 'إزالة العلامة' : 'حفظ علامة',
                icon: Icon(
                  bookmarked ? Icons.bookmark : Icons.bookmark_border,
                  size: 20,
                  color: bookmarked ? kQuranGold : kQuranMuted,
                ),
                onPressed: () => store.toggleBookmark(ayah.surah, ayah.number),
              ),
              if (onTapPlay != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'شغّل من هنا',
                  icon: Icon(
                    isReciting ? Icons.graphic_eq : Icons.play_arrow,
                    size: 20,
                    color: isReciting ? kQuranGold : kQuranMuted,
                  ),
                  onPressed: onTapPlay,
                ),
              Text(
                'سورة $surahName · آية ${arabicNumber(ayah.number)}',
                style: const TextStyle(color: kQuranMuted, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
