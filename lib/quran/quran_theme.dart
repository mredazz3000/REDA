import 'package:material_ui/material_ui.dart';

import 'quran_models.dart';
import 'quran_store.dart';

/// ألوان شاشات القرآن، متسقة مع باقي التطبيق.
const Color kQuranBg = Color(0xFF07211A);
const Color kQuranCard = Color(0xFF0C2B22);
const Color kQuranGreen = Color(0xFF0E7A5F);
const Color kQuranGreenDeep = Color(0xFF0A4F3E);
const Color kQuranGold = Color(0xFFD9B45B);
const Color kQuranInk = Color(0xFFE8F2EE);
const Color kQuranMuted = Color(0xFF8FB3A6);

/// اسم عائلة خط المصحف. بيتستخدم في نص القرآن بس؛ الواجهة كلها تفضل على Tajawal.
const String kQuranFont = 'AmiriQuran';

/// ارتفاع سطر نص المصحف. علامات التشكيل والوقف في Amiri Quran بتطلع فوق الحروف
/// وتحت الصف، فالسطر محتاج مساحة أكبر من خط الواجهة.
const double kQuranLineHeight = 2.1;

/// ستايل نص الآية بخط المصحف.
///
/// أي مكان بيعرض نص قرآن بيستخدم الدالة دي، عشان الخط يتغيّر من مكان واحد
/// والواجهة تفضل بخطها.
TextStyle quranTextStyle({
  required double fontSize,
  Color color = kQuranInk,
  double height = kQuranLineHeight,
}) {
  return TextStyle(
    fontFamily: kQuranFont,
    color: color,
    fontSize: fontSize,
    height: height,
    fontFamilyFallback: const <String>['Tajawal'],
  );
}

/// نافذة حجم الخط، مشتركة بين شاشة القرآن وشاشة القراءة.
Future<void> showFontSizeSheet(BuildContext context, QuranStore store) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: kQuranCard,
    showDragHandle: true,
    builder: (BuildContext context) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: AnimatedBuilder(
            animation: store,
            builder: (BuildContext context, _) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'حجم الخط',
                    style: TextStyle(color: kQuranInk, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: kQuranBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                      textDirection: TextDirection.rtl,
                      style: quranTextStyle(fontSize: store.fontSize),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      IconButton(
                        onPressed: store.fontSize > QuranStore.minFontSize
                            ? () => store.decreaseFontSize()
                            : null,
                        icon: const Icon(Icons.text_decrease),
                        color: kQuranGold,
                        tooltip: 'تصغير الخط',
                      ),
                      Expanded(
                        child: Slider(
                          value: store.fontSize,
                          min: QuranStore.minFontSize,
                          max: QuranStore.maxFontSize,
                          divisions:
                              ((QuranStore.maxFontSize - QuranStore.minFontSize) / 2).round(),
                          activeColor: kQuranGold,
                          label: '${store.fontSize.round()}',
                          onChanged: (double value) => store.setFontSize(value),
                        ),
                      ),
                      IconButton(
                        onPressed: store.fontSize < QuranStore.maxFontSize
                            ? () => store.increaseFontSize()
                            : null,
                        icon: const Icon(Icons.text_increase),
                        color: kQuranGold,
                        tooltip: 'تكبير الخط',
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      );
    },
  );
}

/// إشارة لمصدر النص ورخصته. مطلوبة في رخصة نص تنزيل.
Future<void> showQuranAboutDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: kQuranCard,
          title: const Text('عن نص القرآن', style: TextStyle(color: kQuranInk)),
          content: const SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'نص القرآن الكريم في التطبيق هو نص عثماني من مشروع تنزيل (Tanzil Project)، '
                  'منشور كما هو بدون أي تعديل.',
                  style: TextStyle(color: kQuranInk, height: 1.7),
                ),
                SizedBox(height: 12),
                Text(
                  'المصدر: tanzil.net\n'
                  'الرخصة: Creative Commons Attribution 3.0\n'
                  'حقوق النشر (C) 2007-2026 Tanzil Project',
                  style: TextStyle(color: kQuranMuted, height: 1.7),
                ),
                SizedBox(height: 12),
                Text(
                  'بيانات السور والأجزاء والصفحات من ملف بيانات تنزيل (quran-data.xml) '
                  'المنشور تحت رخصة CC-BY.',
                  style: TextStyle(color: kQuranMuted, height: 1.7),
                ),
                SizedBox(height: 12),
                Text(
                  'البحث بيستخدم نسخة مطبَّعة داخلية فقط؛ النص المعروض والمحفوظ ما بيتغيّرش.',
                  style: TextStyle(color: kQuranMuted, height: 1.7),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('تمام', style: TextStyle(color: kQuranGold)),
            ),
          ],
        ),
      );
    },
  );
}


/// لون تظليل الآية أو الكلمة اللي بتتسمع دلوقتي.
const Color kQuranHighlight = Color(0x38D9B45B);

/// يبني نص الآية كنص غني بخط المصحف: كلمة كلمة لو فيه توقيت، وفي الآخر رقم الآية.
///
/// مكان واحد لبناء النص، عشان الشاشة والاختبارات البصرية يعرضوا نفس الحاجة بالظبط.
List<InlineSpan> quranAyahSpans({
  required String text,
  required int ayahNumber,
  required double fontSize,
  bool isReciting = false,
  List<({int start, int endExclusive})> wordRanges = const <({int start, int endExclusive})>[],
}) {
  final TextStyle base = quranTextStyle(fontSize: fontSize);
  final WidgetSpan badge = WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: AyahNumberBadge(label: arabicNumber(ayahNumber)),
  );
  if (wordRanges.isEmpty) {
    return <InlineSpan>[
      TextSpan(
        text: '$text ',
        style: isReciting ? base.copyWith(backgroundColor: kQuranHighlight) : base,
      ),
      badge,
    ];
  }

  final List<String> words = text.split(' ');
  final Set<int> highlighted = <int>{};
  for (final ({int start, int endExclusive}) range in wordRanges) {
    for (int i = range.start; i < range.endExclusive; i++) {
      highlighted.add(i);
    }
  }
  // التظليل بالخلفية بس: خط المصحف له وزن واحد، والتقيل الصناعي بيبوّظ العلامات.
  final TextStyle lit = base.copyWith(backgroundColor: kQuranHighlight);

  return <InlineSpan>[
    for (int i = 0; i < words.length; i++)
      TextSpan(text: '${words[i]} ', style: highlighted.contains(i) ? lit : base),
    badge,
  ];
}

/// رقم الآية في إطار مزخرف.
class AyahNumberBadge extends StatelessWidget {
  const AyahNumberBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        shape: BoxShape.rectangle,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kQuranGold.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        style: const TextStyle(color: kQuranGold, fontSize: 12, height: 1.4),
      ),
    );
  }
}
