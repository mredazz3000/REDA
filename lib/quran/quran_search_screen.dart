import 'package:material_ui/material_ui.dart';

import 'quran_models.dart';
import 'quran_reader_screen.dart';
import 'quran_repository.dart';
import 'quran_store.dart';
import 'quran_theme.dart';

/// بحث في نص القرآن كامل. بيشتغل بدون إنترنت، على نسخة مطبَّعة داخلية.
class QuranSearchView extends StatefulWidget {
  const QuranSearchView({
    super.key,
    required this.repository,
    required this.store,
  });

  final QuranRepository repository;
  final QuranStore store;

  @override
  State<QuranSearchView> createState() => _QuranSearchViewState();
}

class _QuranSearchViewState extends State<QuranSearchView> {
  final TextEditingController _controller = TextEditingController();
  List<QuranSearchHit>? _hits;
  String _query = '';
  bool _searching = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String raw) async {
    final String query = raw.trim();
    if (query.isEmpty) {
      setState(() {
        _hits = null;
        _query = '';
      });
      return;
    }
    setState(() => _searching = true);
    // نسمح للواجهة ترسم حالة الانتظار قبل ما نبدأ البحث.
    await Future<void>.delayed(Duration.zero);
    final List<QuranSearchHit> hits = widget.repository.search(query);
    if (!mounted) return;
    setState(() {
      _hits = hits;
      _query = query;
      _searching = false;
    });
  }

  void _openHit(Ayah ayah) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => QuranReaderScreen(
          repository: widget.repository,
          store: widget.store,
          ayahs: widget.repository.ayahsOfSurah(ayah.surah),
          title: 'سورة ${widget.repository.meta.surah(ayah.surah).name}',
          initialAyahIndex: ayah.number - 1,
          showSurahHeader: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<QuranSearchHit>? hits = _hits;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _controller,
            textDirection: TextDirection.rtl,
            textInputAction: TextInputAction.search,
            onSubmitted: _runSearch,
            style: const TextStyle(color: kQuranInk),
            decoration: InputDecoration(
              hintText: 'ابحث في القرآن… مثال: الرحمن',
              hintStyle: const TextStyle(color: kQuranMuted),
              prefixIcon: const Icon(Icons.search, color: kQuranGold),
              suffixIcon: IconButton(
                tooltip: 'بحث',
                icon: const Icon(Icons.arrow_back, color: kQuranGold),
                onPressed: () => _runSearch(_controller.text),
              ),
              filled: true,
              fillColor: kQuranCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (_searching)
          const Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(color: kQuranGold),
          )
        else if (hits == null)
          const Expanded(
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  'اكتب كلمة أو أكتر، والبحث بيدوّر في النص كله\nبدون تشكيل، يعني «الرحمن» بتلاقي «ٱلرَّحْمَٰنِ».',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kQuranMuted, height: 1.8),
                ),
              ),
            ),
          )
        else if (hits.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                'مفيش نتائج لـ«$_query»',
                style: const TextStyle(color: kQuranMuted),
              ),
            ),
          )
        else ...<Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${arabicNumber(hits.length)} نتيجة${hits.length >= 200 ? ' (أول ٢٠٠)' : ''}',
                style: const TextStyle(color: kQuranMuted, fontSize: 12),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              itemCount: hits.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int index) {
                final Ayah ayah = hits[index].ayah;
                final SurahInfo surah = widget.repository.meta.surah(ayah.surah);
                return InkWell(
                  onTap: () => _openHit(ayah),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: kQuranCard,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          'سورة ${surah.name} · آية ${arabicNumber(ayah.number)}',
                          style: const TextStyle(color: kQuranGold, fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          ayah.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(color: kQuranInk, fontSize: 16, height: 1.9),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
