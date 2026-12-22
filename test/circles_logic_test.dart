import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:reda/features/circles/circle_models.dart';
import 'package:reda/features/circles/circles_repository.dart';
import 'package:reda/features/circles/invite_code.dart';

import 'circles_test_support.dart';

void main() {
  group('التقدّم', () {
    test('ختمة جديدة: ٣٠ جزء كلهم متاحين وتقدّمها صفر', () {
      final Circle circle =
          Circle(id: 'c', name: 'ختمة', createdBy: 'u', slots: Circle.emptySlots());

      expect(circle.slots.length, kTotalJuz);
      expect(circle.available, 30);
      expect(circle.reading, 0);
      expect(circle.completed, 0);
      expect(circle.progress, 0);
      expect(circle.progressPercent, 0);
      expect(circle.isComplete, isFalse);
    });

    test('التقدّم بيتحسب من الأجزاء المكتملة بس', () {
      final List<JuzSlot> slots = List<JuzSlot>.generate(
        kTotalJuz,
        (int i) => JuzSlot(
          number: i + 1,
          state: i < 10 ? JuzState.done : (i < 15 ? JuzState.reading : JuzState.available),
        ),
      );
      final Circle circle = Circle(id: 'c', name: 'ختمة', createdBy: 'u', slots: slots);

      expect(circle.completed, 10);
      expect(circle.reading, 5);
      expect(circle.available, 15);
      expect(circle.progressPercent, 33);
      expect(circle.progress, closeTo(10 / 30, 0.0001));
    });

    test('الختمة بتخلص لما الـ٣٠ جزء يبقوا مكتملين', () {
      final Circle circle = Circle(
        id: 'c',
        name: 'ختمة',
        createdBy: 'u',
        slots: List<JuzSlot>.generate(
          kTotalJuz,
          (int i) => JuzSlot(number: i + 1, state: JuzState.done),
        ),
      );

      expect(circle.isComplete, isTrue);
      expect(circle.progressPercent, 100);
    });

    test('السطر بيعرض عدد الختمات الكاملة مع تقدّم الجولة', () {
      const CircleSummary summary =
          CircleSummary(id: 'c1', name: 'ختمة رمضان', completed: 7, khatmaCount: 3);

      expect(summary.khatmaCount, 3);
      expect(summary.completed, 7);
      expect(summary.isComplete, isFalse);
      expect(summary.progressPercent, 23);
    });

    test('الجزء بيتجاب برقمه', () {
      final Circle circle =
          Circle(id: 'c', name: 'ختمة', createdBy: 'u', slots: Circle.emptySlots());
      expect(circle.juz(1).number, 1);
      expect(circle.juz(30).number, 30);
    });
  });

  group('كود الدعوة', () {
    test('بيتولّد ٦ حروف من الحروف المسموحة بس', () {
      final Random random = Random(7);
      for (int i = 0; i < 200; i++) {
        final String code = generateInviteCode(random);
        expect(code.length, kInviteLength);
        expect(RegExp('^[A-HJ-NP-Z2-9]{6}\$').hasMatch(code), isTrue,
            reason: 'الكود $code فيه حرف مش مسموح');
      }
    });

    test('بيتطابق مع اللي المستخدم بيكتبه: حروف صغيرة، مسافات، أرقام عربية', () {
      expect(normalizeInviteCode(' abc234 '), 'ABC234');
      expect(normalizeInviteCode('ABC-234'), 'ABC234');
      expect(normalizeInviteCode('abc ٢٣٤'), 'ABC234');
      expect(isValidInviteCode('abc234'), isTrue);
      expect(isValidInviteCode('AB1O23'), isFalse, reason: '١ و O و 1 مش في الأبجدية');
      expect(isValidInviteCode('ABC23'), isFalse);
      expect(isValidInviteCode(''), isFalse);
    });

    test('الكود العشوائي مش بيتكرر في نفس الجلسة', () {
      final Random random = Random(3);
      final Set<String> seen = <String>{};
      for (int i = 0; i < 100; i++) {
        seen.add(generateInviteCode(random));
      }
      expect(seen.length, greaterThan(90));
    });
  });

  group('الحجز', () {
    test('حجز جزء فاضي بينجح وبيسجّل صاحبه', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository();
      await repo.createCircle(name: 'ختمة', displayName: 'محمد');

      await repo.claimJuz(circleId: 'circle-1', number: 5, displayName: 'محمد');

      final JuzSlot slot = repo.claims['circle-1']![5]!;
      expect(slot.state, JuzState.reading);
      expect(slot.ownerUid, 'uid-me');
      expect(slot.ownerName, 'محمد');
    });

    test('اتنين بيحجزوا نفس الجزء في نفس اللحظة: واحد بس بينجح', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository();
      await repo.createCircle(name: 'ختمة', displayName: 'محمد');

      // الاتنين مستنيين نفس اللحظة، وبعدها بيتنفذوا واحد ورا التاني من غير فاصل.
      repo.raceGate = Completer<void>();
      final Future<void> first =
          repo.claimJuz(circleId: 'circle-1', number: 7, displayName: 'محمد');
      final Future<void> second =
          repo.claimJuz(circleId: 'circle-1', number: 7, displayName: 'أحمد');
      repo.raceGate!.complete();
      repo.raceGate = null;

      final List<Object?> results = await Future.wait<Object?>(
        <Future<Object?>>[
          first.then<Object?>((_) => null).catchError((Object e) => e),
          second.then<Object?>((_) => null).catchError((Object e) => e),
        ],
      );

      final int successes = results.where((Object? r) => r == null).length;
      final int conflicts = results
          .whereType<CirclesException>()
          .where((CirclesException e) => e.error == CirclesError.alreadyClaimed)
          .length;

      expect(successes, 1, reason: 'جزء واحد مستحيل يتحجز مرتين');
      expect(conflicts, 1);
      expect(repo.claims['circle-1']!.length, 1);
    });

    test('الجزء المحجوز بيرفض الحجز التاني', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository();
      await repo.createCircle(name: 'ختمة', displayName: 'محمد');
      await repo.claimJuz(circleId: 'circle-1', number: 3, displayName: 'محمد');

      await expectLater(
        () => repo.claimJuz(circleId: 'circle-1', number: 3, displayName: 'أحمد'),
        throwsA(isA<CirclesException>().having(
            (CirclesException e) => e.error, 'error', CirclesError.alreadyClaimed)),
      );
    });

    test('فك الحجز بيرجّع الجزء متاح تاني', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository();
      await repo.createCircle(name: 'ختمة', displayName: 'محمد');
      await repo.claimJuz(circleId: 'circle-1', number: 4, displayName: 'محمد');

      await repo.releaseJuz(
        circleId: 'circle-1',
        slot: const JuzSlot(number: 4, state: JuzState.reading),
      );

      expect(repo.claims['circle-1']!.containsKey(4), isFalse);
      // وممكن حد يحجزه تاني بعد كده.
      await repo.claimJuz(circleId: 'circle-1', number: 4, displayName: 'أحمد');
      expect(repo.claims['circle-1']![4]!.ownerName, 'أحمد');
    });

    test('مش من حقك تفك حجز حد تاني', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository();
      await repo.createCircle(name: 'ختمة', displayName: 'محمد');
      repo.claims['circle-1']![9] = const JuzSlot(
        number: 9,
        state: JuzState.reading,
        ownerUid: 'uid-other',
        ownerName: 'أحمد',
      );

      await expectLater(
        () => repo.releaseJuz(
            circleId: 'circle-1', slot: const JuzSlot(number: 9, state: JuzState.reading)),
        throwsA(isA<CirclesException>()
            .having((CirclesException e) => e.error, 'error', CirclesError.notOwner)),
      );
      expect(repo.claims['circle-1']!.containsKey(9), isTrue);
    });

    test('مفيش نت: الحجز بيرفض برسالة واضحة مش بنجاح وهمي', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(offline: true);
      repo.claims['circle-1'] = <int, JuzSlot>{};

      await expectLater(
        () => repo.claimJuz(circleId: 'circle-1', number: 1, displayName: 'محمد'),
        throwsA(isA<CirclesException>()
            .having((CirclesException e) => e.error, 'error', CirclesError.offline)
            .having((CirclesException e) => e.message, 'message', contains('مفيش اتصال'))),
      );
    });

    test('إنهاء القراءة بيحول الحالة من قيد القراءة لمكتمل', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository();
      await repo.createCircle(name: 'ختمة', displayName: 'محمد');
      await repo.claimJuz(circleId: 'circle-1', number: 2, displayName: 'محمد');

      await repo.markJuzDone(
        circleId: 'circle-1',
        slot: const JuzSlot(number: 2, state: JuzState.reading),
      );

      expect(repo.claims['circle-1']![2]!.state, JuzState.done);
    });
  });
}
