/// اختبارات قواعد الدمج: القرارات اللي المزامنة بتاخدها لما جهازين
/// بيعدلوا نفس الحاجة.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:reda/sync/sync_models.dart';

void main() {
  group('موضع القراءة: آخر قراءة تغلب', () {
    test('الجهاز اللي قرأ أحدث هو اللي يكسب', () {
      final QuranSync older = QuranSync(lastRead: '2:255', lastReadAt: 100);
      final QuranSync newer = QuranSync(lastRead: '18:10', lastReadAt: 200);
      expect(older.merge(newer).lastRead, '18:10');
      expect(newer.merge(older).lastRead, '18:10');
    });

    test('لو الاتنين في نفس اللحظة، المحلي بيفضل (مفيش فقد)', () {
      final QuranSync local = QuranSync(lastRead: '1:1', lastReadAt: 500);
      final QuranSync remote = QuranSync(lastRead: '36:1', lastReadAt: 500);
      expect(local.merge(remote).lastRead, '1:1');
    });
  });

  group('العلامات: كل علامة لوحدها', () {
    test('علامة اتضافت على جهاز وعلامة تانية على جهاز تاني: الاتنين موجودين', () {
      final QuranSync a = QuranSync(
        bookmarks: <String, bool>{'2:255': true},
        bookmarkStamps: <String, int>{'2:255': 100},
      );
      final QuranSync b = QuranSync(
        bookmarks: <String, bool>{'18:10': true},
        bookmarkStamps: <String, int>{'18:10': 200},
      );
      expect(a.merge(b).activeBookmarks, <String>['18:10', '2:255']);
    });

    test('علامة اتشالت بعدين ما ترجعش من نسخة أقدم', () {
      final QuranSync removed = QuranSync(
        bookmarks: <String, bool>{'2:255': false},
        bookmarkStamps: <String, int>{'2:255': 300},
      );
      final QuranSync oldCopy = QuranSync(
        bookmarks: <String, bool>{'2:255': true},
        bookmarkStamps: <String, int>{'2:255': 100},
      );
      expect(removed.merge(oldCopy).activeBookmarks, isEmpty);
      expect(oldCopy.merge(removed).activeBookmarks, isEmpty);
    });
  });

  group('السبحة: الأعلى في نفس اليوم، ومفيش يوم بيضيع', () {
    test('نفس اليوم: بناخد الأعلى مش المجموع', () {
      final TasbihSync a = TasbihSync(days: <String, int>{'2026-12-22': 40});
      final TasbihSync b = TasbihSync(days: <String, int>{'2026-12-22': 65});
      expect(a.merge(b).countFor('2026-12-22'), 65);
      expect(b.merge(a).countFor('2026-12-22'), 65);
    });

    test('أيام مختلفة: كل يوم بيفضل في السجل', () {
      final TasbihSync a = TasbihSync(days: <String, int>{'2026-12-21': 33});
      final TasbihSync b = TasbihSync(days: <String, int>{'2026-12-22': 99});
      final TasbihSync merged = a.merge(b);
      expect(merged.countFor('2026-12-21'), 33);
      expect(merged.countFor('2026-12-22'), 99);
    });

    test('الهدف: آخر تعديل هو اللي يكسب', () {
      final TasbihSync a = TasbihSync(target: 33, targetAt: 10);
      final TasbihSync b = TasbihSync(target: 99, targetAt: 20);
      expect(a.merge(b).target, 99);
    });
  });

  group('الصيام: يوم ليوم، ومفيش يوم بيتشال', () {
    test('يوم موجود على جهاز وناقص على التاني: بيفضل', () {
      final FastingSync a = FastingSync(
        days: <String, String>{'2026-03-01': 'fasted'},
        stamps: <String, int>{'2026-03-01': 10},
      );
      final FastingSync b = FastingSync(
        days: <String, String>{'2026-03-02': 'missed'},
        stamps: <String, int>{'2026-03-02': 20},
      );
      final FastingSync merged = a.merge(b);
      expect(merged.days.length, 2);
      expect(merged.days['2026-03-01'], 'fasted');
      expect(merged.days['2026-03-02'], 'missed');
    });

    test('نفس اليوم بحالتين: الأحدث تعديلاً يكسب، واليوم نفسه مبيختفيش', () {
      final FastingSync a = FastingSync(
        days: <String, String>{'2026-03-01': 'fasted'},
        stamps: <String, int>{'2026-03-01': 50},
      );
      final FastingSync b = FastingSync(
        days: <String, String>{'2026-03-01': 'exempt'},
        stamps: <String, int>{'2026-03-01': 40},
      );
      expect(a.merge(b).days['2026-03-01'], 'fasted');
      expect(b.merge(a).days['2026-03-01'], 'fasted');
      expect(a.merge(b).days.containsKey('2026-03-01'), isTrue);
    });
  });

  group('الأذكار: بتتصفّر كل يوم', () {
    test('نفس اليوم: الأعلى لكل ذكر', () {
      final AdhkarSync a = AdhkarSync(day: '2026-12-22', counts: <String, int>{'sabah-1': 3});
      final AdhkarSync b = AdhkarSync(day: '2026-12-22', counts: <String, int>{'sabah-1': 5, 'masa-1': 2});
      final AdhkarSync merged = a.merge(b);
      expect(merged.counts['sabah-1'], 5);
      expect(merged.counts['masa-1'], 2);
    });

    test('يوم أحدث بيغلب اليوم القديم بالكامل', () {
      final AdhkarSync old = AdhkarSync(day: '2026-12-21', counts: <String, int>{'sabah-1': 7});
      final AdhkarSync today = AdhkarSync(day: '2026-12-22', counts: <String, int>{'sabah-1': 1});
      expect(old.merge(today).day, '2026-12-22');
      expect(old.merge(today).counts['sabah-1'], 1);
      expect(today.merge(old).day, '2026-12-22');
    });
  });

  group('الترميز: JSON بيرجع زي ما دخل', () {
    test('كل النماذج بتلف وتدور من غير فقد', () {
      final QuranSync quran = QuranSync(
        bookmarks: <String, bool>{'2:255': true, '18:10': false},
        bookmarkStamps: <String, int>{'2:255': 1, '18:10': 2},
        lastRead: '2:255',
        lastReadAt: 9,
      );
      final QuranSync quranBack = QuranSync.fromJson(quran.toJson());
      expect(quranBack.activeBookmarks, <String>['2:255']);
      expect(quranBack.lastRead, '2:255');
      expect(quranBack.lastReadAt, 9);

      final FastingSync fasting = FastingSync(
        days: <String, String>{'2026-03-01': 'fasted'},
        stamps: <String, int>{'2026-03-01': 3},
      );
      expect(FastingSync.fromJson(fasting.toJson()).days['2026-03-01'], 'fasted');

      final TasbihSync tasbih = TasbihSync(days: <String, int>{'2026-12-22': 12}, target: 99, targetAt: 4);
      expect(TasbihSync.fromJson(tasbih.toJson()).countFor('2026-12-22'), 12);
      expect(TasbihSync.fromJson(tasbih.toJson()).target, 99);
    });
  });
}
