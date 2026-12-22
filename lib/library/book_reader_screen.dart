import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../app/theme/reda_theme.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'library_catalogue.dart';
import 'library_models.dart';
import 'library_repository.dart';
import 'library_search_screen.dart';
import 'library_store.dart';

/// عنصر واحد في قائمة القراءة: عنوان فصل، أو فقرة.
class ReaderItem {
  const ReaderItem({
    required this.chapterIndex,
    required this.chapter,
    this.paragraphIndex,
  });

  final int chapterIndex;
  final BookChapter chapter;

  /// `null` معناه إن العنصر ده عنوان فصل.
  final int? paragraphIndex;

  bool get isHeading => paragraphIndex == null;
}

/// بيحوّل جزء لمجموعة عناصر مسطّحة: كل فصل بيطلع عنوانه وبعده فقراته.
List<ReaderItem> buildReaderItems(BookVolume volume) {
  final List<ReaderItem> items = <ReaderItem>[];
  for (int index = 0; index < volume.chapters.length; index++) {
    final BookChapter chapter = volume.chapters[index];
    items.add(ReaderItem(chapterIndex: index, chapter: chapter));
    for (int p = 0; p < chapter.paragraphs.length; p++) {
      items.add(
        ReaderItem(chapterIndex: index, chapter: chapter, paragraphIndex: p),
      );
    }
  }
  return items;
}

/// أول عنصر في القائمة بيخص الفصل رقم كام.
int? firstItemIndexOfChapter(List<ReaderItem> items, int chapterIndex) {
  for (int i = 0; i < items.length; i++) {
    if (items[i].chapterIndex == chapterIndex) return i;
  }
  return null;
}

/// قارئ الكتاب: فصول وأجزاء، بحث، علامات، حجم خط، ورجوع لمكان الوقوف.
class BookReaderScreen extends StatefulWidget {
  const BookReaderScreen({
    super.key,
    required this.store,
    required this.book,
    this.initialVolume,
    this.initialChapter,
  });

  final LibraryStore store;
  final LibraryBook book;
  final int? initialVolume;
  final int? initialChapter;

  @override
  State<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends State<BookReaderScreen> {
  final ItemScrollController _scroll = ItemScrollController();
  final ItemPositionsListener _positions = ItemPositionsListener.create();
  late int _volume;
  BookVolume? _data;
  List<ReaderItem> _items = const <ReaderItem>[];
  String? _error;
  bool _loading = true;
  int _currentChapter = 0;
  int? _pendingChapter;

  @override
  void initState() {
    super.initState();
    final ReadingPosition? saved = widget.store.positionOf(widget.book.id);
    _volume = widget.initialVolume ??
        (saved != null && saved.volume <= widget.book.volumes ? saved.volume : 1);
    _pendingChapter = widget.initialChapter ??
        (saved != null && saved.volume == _volume ? saved.chapterIndex : null);
    _positions.itemPositions.addListener(_onScroll);
    _loadVolume(_volume);
  }

  @override
  void dispose() {
    _positions.itemPositions.removeListener(_onScroll);
    super.dispose();
  }

  Future<void> _loadVolume(int volume) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final BookVolume data =
          await widget.store.repository.loadVolume(widget.book.id, volume);
      if (!mounted) return;
      setState(() {
        _volume = volume;
        _data = data;
        _items = buildReaderItems(data);
        _loading = false;
      });
      final int? target = _pendingChapter;
      _pendingChapter = null;
      if (target != null) {
        final int? index = firstItemIndexOfChapter(_items, target);
        if (index != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_scroll.isAttached) return;
            _scroll.jumpTo(index: index);
          });
        }
      }
    } on LibraryException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  void _onScroll() {
    if (_items.isEmpty) return;
    final Iterable<ItemPosition> visible = _positions.itemPositions.value;
    if (visible.isEmpty) return;
    final ItemPosition first = visible.reduce(
      (ItemPosition a, ItemPosition b) => a.index <= b.index ? a : b,
    );
    if (first.index < 0 || first.index >= _items.length) return;
    final int chapter = _items[first.index].chapterIndex;
    if (chapter == _currentChapter) return;
    setState(() => _currentChapter = chapter);
    unawaited(
      widget.store.savePosition(
        bookId: widget.book.id,
        volume: _volume,
        chapterIndex: chapter,
      ),
    );
  }

  BookChapter? get _currentChapterData {
    final BookVolume? data = _data;
    if (data == null) return null;
    if (_currentChapter < 0 || _currentChapter >= data.chapters.length) return null;
    return data.chapters[_currentChapter];
  }

  Future<void> _toggleBookmark() async {
    final BookChapter? chapter = _currentChapterData;
    if (chapter == null) return;
    final bool added = await widget.store.toggleBookmark(
      bookId: widget.book.id,
      bookTitle: widget.book.title,
      volume: _volume,
      chapterIndex: _currentChapter,
      chapterTitle: chapter.title,
      snippet: chapter.paragraphs.isEmpty ? '' : chapter.paragraphs.first,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(added ? 'العلامة اتضافت' : 'العلامة اتشالت'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openToc() {
    final BookVolume? data = _data;
    if (data == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RedaColors.card,
      builder: (BuildContext context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.92,
          builder: (BuildContext context, ScrollController controller) {
            return Column(
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'الفهرس',
                    style: TextStyle(
                      color: RedaColors.gold,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: controller,
                    itemCount: data.chapters.length,
                    itemBuilder: (BuildContext context, int index) {
                      final BookChapter chapter = data.chapters[index];
                      final int indent = ((chapter.level - 1) * 12).clamp(0, 48);
                      final bool active = index == _currentChapter;
                      return InkWell(
                        onTap: () {
                          Navigator.of(context).pop();
                          final int? target =
                              firstItemIndexOfChapter(_items, index);
                          if (target != null && _scroll.isAttached) {
                            _scroll.scrollTo(
                              index: target,
                              duration: const Duration(milliseconds: 320),
                            );
                          }
                        },
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(16, 10, 16 + indent.toDouble(), 10),
                          child: Text(
                            chapter.title.isEmpty
                                ? 'فصل ${arabicNumber(index + 1)}'
                                : chapter.title,
                            style: TextStyle(
                              color: active ? RedaColors.gold : RedaColors.ink,
                              fontSize: chapter.level <= 1 ? 14 : 13,
                              height: 1.6,
                              fontWeight: chapter.level <= 1
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openFontSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: RedaColors.card,
      builder: (BuildContext context) {
        return AnimatedBuilder(
          animation: widget.store,
          builder: (BuildContext context, _) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'حجم الخط',
                    style: TextStyle(
                      color: RedaColors.gold,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
                    style: TextStyle(
                      color: RedaColors.ink,
                      fontSize: widget.store.fontSize,
                      height: 1.9,
                    ),
                  ),
                  Slider(
                    value: widget.store.fontSize,
                    min: LibraryCatalogue.minFontSize,
                    max: LibraryCatalogue.maxFontSize,
                    divisions: (LibraryCatalogue.maxFontSize -
                            LibraryCatalogue.minFontSize)
                        .round(),
                    activeColor: RedaColors.gold,
                    label: arabicNumber(widget.store.fontSize.round()),
                    onChanged: (double value) => widget.store.setFontSize(value),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LibrarySearchScreen(
          store: widget.store,
          book: widget.book,
          onOpen: (int volume, int chapterIndex) {
            Navigator.of(context).pop();
            if (volume != _volume) {
              _pendingChapter = chapterIndex;
              _loadVolume(volume);
            } else {
              final int? target = firstItemIndexOfChapter(_items, chapterIndex);
              if (target != null && _scroll.isAttached) {
                _scroll.scrollTo(
                  index: target,
                  duration: const Duration(milliseconds: 320),
                );
              }
            }
          },
        ),
      ),
    );
  }

  void _openBookmarks() {
    final List<Bookmark> marks = widget.store.bookmarksFor(widget.book.id);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RedaColors.card,
      builder: (BuildContext context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (BuildContext context, ScrollController controller) {
            return Column(
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'العلامات',
                    style: TextStyle(
                      color: RedaColors.gold,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: marks.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 30),
                            child: Text(
                              'مفيش علامات في الكتاب ده.\nاضغط علامة في شريط القارئ عشان تحفظ مكانك.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: RedaColors.muted, height: 1.9),
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: controller,
                          itemCount: marks.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (BuildContext context, int index) {
                            final Bookmark mark = marks[index];
                            return ListTile(
                              title: Text(
                                mark.chapterTitle.isEmpty
                                    ? 'فصل ${arabicNumber(mark.chapterIndex + 1)}'
                                    : mark.chapterTitle,
                                style: const TextStyle(
                                  color: RedaColors.ink,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                'الجزء ${arabicNumber(mark.volume)} · ${mark.snippet}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: RedaColors.muted,
                                  fontSize: 11,
                                  height: 1.7,
                                ),
                              ),
                              onTap: () {
                                Navigator.of(context).pop();
                                if (mark.volume != _volume) {
                                  _pendingChapter = mark.chapterIndex;
                                  _loadVolume(mark.volume);
                                } else {
                                  final int? target = firstItemIndexOfChapter(
                                    _items,
                                    mark.chapterIndex,
                                  );
                                  if (target != null && _scroll.isAttached) {
                                    _scroll.scrollTo(
                                      index: target,
                                      duration: const Duration(milliseconds: 320),
                                    );
                                  }
                                }
                              },
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: RedaColors.muted,
                                  size: 20,
                                ),
                                onPressed: () async {
                                  Navigator.of(context).pop();
                                  await widget.store.removeBookmark(mark);
                                },
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final bool marked = widget.store.isBookmarked(
          widget.book.id,
          _volume,
          _currentChapter,
        );
        return Scaffold(
          backgroundColor: RedaColors.bg,
          appBar: AppBar(
            title: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(widget.book.title, style: const TextStyle(fontSize: 15)),
                Text(
                  widget.book.volumes > 1
                      ? 'الجزء ${arabicNumber(_volume)} من ${arabicNumber(widget.book.volumes)}'
                      : widget.book.author,
                  style: const TextStyle(
                    color: RedaColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              IconButton(
                tooltip: 'بحث جوه الكتاب',
                onPressed: _data == null ? null : _openSearch,
                icon: const Icon(Icons.search_rounded),
              ),
              IconButton(
                tooltip: 'العلامات',
                onPressed: _data == null ? null : _openBookmarks,
                icon: const Icon(Icons.bookmarks_outlined),
              ),
              IconButton(
                tooltip: marked ? 'شيل العلامة' : 'علّم المكان',
                onPressed: _data == null ? null : _toggleBookmark,
                icon: Icon(
                  marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                  color: marked ? RedaColors.gold : null,
                ),
              ),
              IconButton(
                tooltip: 'حجم الخط',
                onPressed: _openFontSheet,
                icon: const Icon(Icons.format_size_rounded),
              ),
              if (widget.book.volumes > 1)
                PopupMenuButton<int>(
                  tooltip: 'الأجزاء',
                  icon: const Icon(Icons.layers_outlined),
                  onSelected: (int value) {
                    _pendingChapter = 0;
                    _loadVolume(value);
                  },
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<int>>[
                    for (final LibraryVolumeFile file in widget.book.files)
                      PopupMenuItem<int>(
                        value: file.volume,
                        child: Text(
                          'الجزء ${arabicNumber(file.volume)}',
                          style: TextStyle(
                            color: file.volume == _volume
                                ? RedaColors.gold
                                : RedaColors.ink,
                          ),
                        ),
                      ),
                  ],
                ),
              IconButton(
                tooltip: 'الفهرس',
                onPressed: _data == null ? null : _openToc,
                icon: const Icon(Icons.list_rounded),
              ),
            ],
          ),
          body: _buildBody(),
        );
      },
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2, color: RedaColors.gold),
        ),
      );
    }
    final String? error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: RedaColors.muted, height: 1.9),
          ),
        ),
      );
    }
    return ScrollablePositionedList.builder(
      itemScrollController: _scroll,
      itemPositionsListener: _positions,
      itemCount: _items.length,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
      itemBuilder: (BuildContext context, int index) {
        final ReaderItem item = _items[index];
        if (item.isHeading) {
          return _ChapterHeading(chapter: item.chapter);
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            item.chapter.paragraphs[item.paragraphIndex!],
            textAlign: TextAlign.justify,
            style: TextStyle(
              color: RedaColors.ink,
              fontSize: widget.store.fontSize,
              height: 1.95,
            ),
          ),
        );
      },
    );
  }
}

class _ChapterHeading extends StatelessWidget {
  const _ChapterHeading({required this.chapter});

  final BookChapter chapter;

  @override
  Widget build(BuildContext context) {
    if (chapter.title.isEmpty) return const SizedBox(height: 8);
    final bool major = chapter.level <= 1;
    return Padding(
      padding: EdgeInsets.only(top: major ? 26 : 18, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            chapter.title,
            style: TextStyle(
              color: RedaColors.gold,
              fontSize: major ? 17 : 15,
              fontWeight: FontWeight.w700,
              height: 1.7,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            height: 1,
            color: RedaColors.gold.withValues(alpha: 0.22),
          ),
          if (chapter.page != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'ص ${arabicNumber(chapter.page!)}',
              style: const TextStyle(color: RedaColors.muted, fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }
}
