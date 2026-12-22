import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reda/features/duas/duas_data.dart';

void main() {
  group('بيانات الأدعية', () {
    test('كل دعاء له نص ومرجع ومصدر، والـid مش متكرر', () {
      final List<Dua> all = kAllDuas;
      expect(all.length, greaterThanOrEqualTo(12));

      final Set<String> ids = <String>{};
      for (final Dua dua in all) {
        expect(dua.id.trim(), isNotEmpty);
        expect(ids.add(dua.id), isTrue, reason: 'الـid ${dua.id} متكرر');
        expect(dua.title.trim(), isNotEmpty);
        expect(dua.text.trim(), isNotEmpty, reason: '${dua.id} نصه فاضي');
        expect(dua.reference.trim(), isNotEmpty, reason: '${dua.id} من غير مرجع');
        expect(dua.source.trim(), isNotEmpty, reason: '${dua.id} من غير مصدر');
      }
    });

    test('كل مجموعة فيها أدعية، وعنوانها ومصدرها مكتوبين', () {
      expect(kDuaCategories, isNotEmpty);
      final Set<String> categoryIds = <String>{};
      for (final DuaCategory category in kDuaCategories) {
        expect(categoryIds.add(category.id), isTrue);
        expect(category.title.trim(), isNotEmpty);
        expect(category.subtitle.trim(), isNotEmpty);
        expect(category.items, isNotEmpty, reason: '${category.id} فاضية');
      }
    });

    test('كل نص قرآني موجود حرفيًا في ملف تنزيل، بدون أي تعديل', () {
      final String quran = File('assets/quran/quran-uthmani.txt').readAsStringSync();
      final Iterable<Dua> fromQuran = kAllDuas.where(
        (Dua dua) => dua.source.contains('quran-uthmani.txt'),
      );
      expect(fromQuran.length, greaterThanOrEqualTo(5));
      for (final Dua dua in fromQuran) {
        expect(
          quran.contains(dua.text),
          isTrue,
          reason: 'نص ${dua.id} مش موجود حرفيًا في ملف القرآن',
        );
        expect(dua.reference, contains('سورة'));
        expect(dua.reference, contains('الآية'));
      }
    });

    test('كل حديث مرجعه مكتوب وليه لينك على sunnah.com', () {
      final Iterable<Dua> fromHadith = kAllDuas.where(
        (Dua dua) => dua.source.startsWith('https://sunnah.com/'),
      );
      expect(fromHadith.length, greaterThanOrEqualTo(8));
      for (final Dua dua in fromHadith) {
        expect(dua.reference, contains('حديث'));
        expect(dua.reference, anyOf(contains('البخاري'), contains('مسلم')));
        expect(
          RegExp(r'^https://sunnah\.com/(bukhari|muslim):\d+$').hasMatch(dua.source),
          isTrue,
          reason: 'مصدر ${dua.id} مش لينك صحيح: ${dua.source}',
        );
      }
    });

    test('مفيش نص دعاء مكرر', () {
      final Set<String> texts = <String>{};
      for (final Dua dua in kAllDuas) {
        expect(texts.add(dua.text), isTrue, reason: '${dua.id} نصه مكرر');
      }
    });
  });
}
