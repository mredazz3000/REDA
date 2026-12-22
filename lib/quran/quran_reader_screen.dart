import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import 'quran_models.dart';
import 'quran_repository.dart';
import 'quran_store.dart';
import 'quran_theme.dart';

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
  });

  final QuranRepository repository;
  final QuranStore store;
  final List<Ayah> ayahs;
  final String title;

  /// ترتيب الآية داخل القائمة اللي بتُعرض (يبدأ من صفر).
  final int initialAyahIndex;
  final bool showSurahHeader;

  @override
  State<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends State<QuranReaderScreen> {
  final ItemScrollController _scrollController = ItemScrollController();
  final ItemPositionsListener _positionsListener = ItemPositionsListener.create();
  Timer? _saveTimer;

  int get _headerOffset => widget.showSurahHeader ? 1 : 0;

  @override
  void initState() {
    super.initState();
    _positionsListener.itemPositions.addListener(_onScroll);
    if (widget.initialAyahIndex > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToInitial());
    }
  }

  void _jumpToInitial() {
    if (!_scrollController.isAttached) return;
    _scrollController.jumpTo(index: widget.initialAyahIndex + _headerOffset);
  }

  @override
  void dispose() {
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
          animation: widget.store,
          builder: (BuildContext context, _) {
            return ScrollablePositionedList.builder(
              itemCount: widget.ayahs.length + _headerOffset,
              itemScrollController: _scrollController,
              itemPositionsListener: _positionsListener,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 56),
              itemBuilder: (BuildContext context, int itemIndex) {
                if (_headerOffset == 1 && itemIndex == 0) {
                  return _SurahHeader(surah: widget.repository.meta.surah(widget.ayahs.first.surah));
                }
                return _AyahTile(
                  ayah: widget.ayahs[itemIndex - _headerOffset],
                  store: widget.store,
                  repository: widget.repository,
                  fontSize: widget.store.fontSize,
                );
              },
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
  });

  final Ayah ayah;
  final QuranStore store;
  final QuranRepository repository;
  final double fontSize;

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
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: '${ayah.text} '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: AyahNumberBadge(label: arabicNumber(ayah.number)),
                ),
              ],
            ),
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
