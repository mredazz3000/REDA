import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/reda_theme.dart';
import '../../quran/quran_models.dart' show arabicNumber;
import 'library_models.dart';
import 'library_repository.dart';
import 'library_search.dart';
import 'library_store.dart';

/// بحث جوه كتاب واحد، على النص المنزّل على الجهاز.
class LibrarySearchScreen extends StatefulWidget {
  const LibrarySearchScreen({
    super.key,
    required this.store,
    required this.book,
    required this.onOpen,
  });

  final LibraryStore store;
  final LibraryBook book;

  /// بيتنادى لما المستخدم يختار نتيجة: الجزء ورقم الفصل.
  final void Function(int volume, int chapterIndex) onOpen;

  @override
  State<LibrarySearchScreen> createState() => _LibrarySearchScreenState();
}

class _LibrarySearchScreenState extends State<LibrarySearchScreen> {
  final TextEditingController _controller = TextEditingController();
  BookSearchIndex? _index;
  bool _building = true;
  String? _error;
  List<SearchHit> _hits = const <SearchHit>[];
  String _lastQuery = '';

  @override
  void initState() {
    super.initState();
    unawaited(_buildIndex());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _buildIndex() async {
    try {
      final List<BookVolume> volumes =
          await widget.store.repository.loadBook(widget.book.id);
      if (!mounted) return;
      setState(() {
        _index = BookSearchIndex(widget.book.id, volumes);
        _building = false;
      });
    } on LibraryException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _building = false;
      });
    }
  }

  void _run(String query) {
    final BookSearchIndex? index = _index;
    if (index == null) return;
    setState(() {
      _lastQuery = query;
      _hits = index.search(query);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RedaColors.bg,
      appBar: AppBar(
        title: Text('بحث في ${widget.book.title}', style: const TextStyle(fontSize: 14)),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _run,
              style: const TextStyle(color: RedaColors.ink, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'اكتب كلمة أو جملة',
                hintStyle: const TextStyle(color: RedaColors.muted, fontSize: 14),
                prefixIcon: const Icon(Icons.search_rounded, color: RedaColors.muted),
                filled: true,
                fillColor: RedaColors.card,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(child: _buildResults()),
        ],
      ),
    );
  }

  Widget _buildResults() {
    if (_building) {
      return const Center(
        child: SizedBox(
          width: 22,
          height: 22,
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
    if (_lastQuery.trim().length < 2) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 30),
          child: Text(
            'اكتب حرفين على الأقل.\nالبحث بيشتغل على النص المنزّل على جهازك، فمحتاجش نت.',
            textAlign: TextAlign.center,
            style: TextStyle(color: RedaColors.muted, height: 1.9),
          ),
        ),
      );
    }
    if (_hits.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 30),
          child: Text(
            'مفيش نتايج. جرّب كلمة أقصر أو صيغة تانية.',
            textAlign: TextAlign.center,
            style: TextStyle(color: RedaColors.muted, height: 1.9),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      itemCount: _hits.length,
      separatorBuilder: (_, _) => const Divider(height: 1, color: Colors.white12),
      itemBuilder: (BuildContext context, int index) {
        final SearchHit hit = _hits[index];
        return ListTile(
          onTap: () => widget.onOpen(hit.volume, hit.chapterIndex),
          title: Text(
            hit.chapterTitle.isEmpty
                ? 'فصل ${arabicNumber(hit.chapterIndex + 1)}'
                : hit.chapterTitle,
            style: const TextStyle(
              color: RedaColors.gold,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            hit.snippet,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: RedaColors.ink, fontSize: 13, height: 1.8),
          ),
          trailing: Text(
            'ج ${arabicNumber(hit.volume)}',
            style: const TextStyle(color: RedaColors.muted, fontSize: 10),
          ),
        );
      },
    );
  }
}
