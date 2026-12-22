import 'package:flutter_test/flutter_test.dart';
import 'package:reda/features/circles/circle_models.dart';
import 'package:reda/features/circles/circles_controller.dart';

import 'circles_test_support.dart';

void main() {
  test('التهيئة بتحمّل الاسم وقائمة الحلقات وتبقى جاهزة', () async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    final CirclesController controller = CirclesController(repository: repo);
    addTearDown(controller.dispose);

    await controller.init();

    expect(controller.status, CirclesStatus.ready);
    expect(controller.uid, 'uid-me');
    expect(controller.displayName, 'محمد');
    expect(controller.hasDisplayName, isTrue);
  });

  test('مفيش نت: الحالة بتبقى «مفيش اتصال» برسالة صريحة', () async {
    final CirclesController controller =
        CirclesController(repository: FakeCirclesRepository(offline: true));
    addTearDown(controller.dispose);

    await controller.init();

    expect(controller.status, CirclesStatus.offline);
    expect(controller.errorMessage, contains('مفيش اتصال'));
  });

  test('من غير اسم: إنشاء حلقة بيترفض وبرسالة مفهومة، ومفيش حلقة بتتعمل', () async {
    final FakeCirclesRepository repo = FakeCirclesRepository();
    final CirclesController controller = CirclesController(repository: repo);
    addTearDown(controller.dispose);
    await controller.init();

    final Circle? created = await controller.createCircle('ختمة');

    expect(created, isNull);
    expect(repo.createCalls, 0);
    expect(controller.errorMessage, contains('اسمك'));
  });

  test('بالاسم: إنشاء حلقة بينجح وبيرجع الحلقة', () async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    final CirclesController controller = CirclesController(repository: repo);
    addTearDown(controller.dispose);
    await controller.init();

    final Circle? created = await controller.createCircle('ختمة رمضان');

    expect(created, isNotNull);
    expect(created!.name, 'ختمة رمضان');
    expect(repo.createCalls, 1);
  });

  test('الحجز بينجح، والتعارض بيرجع فشل مع سبب — مش رسالة نجاح', () async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    final CirclesController controller = CirclesController(repository: repo);
    addTearDown(controller.dispose);
    await controller.init();
    final Circle? created = await controller.createCircle('ختمة');
    await controller.openCircle(created!.id);
    await Future<void>.delayed(Duration.zero);

    final bool first = await controller.claim(3);
    expect(first, isTrue);

    repo.claims[created.id]![3] = const JuzSlot(
      number: 3,
      state: JuzState.reading,
      ownerUid: 'uid-other',
      ownerName: 'أحمد',
    );
    final bool second = await controller.claim(3);
    expect(second, isFalse);
    expect(controller.errorMessage, isNotEmpty);
  });

  test('الانضمام بكود غلط بيرجع فشل ورسالة', () async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    final CirclesController controller = CirclesController(repository: repo);
    addTearDown(controller.dispose);
    await controller.init();

    final Circle? joined = await controller.joinByCode('XXXXXX');

    expect(joined, isNull);
    expect(controller.errorMessage, contains('الكود'));
  });

  test('الانضمام بكود صح بينجح', () async {
    final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
    final CirclesController controller = CirclesController(repository: repo);
    addTearDown(controller.dispose);
    await controller.init();

    final Circle? joined = await controller.joinByCode('abc234');

    expect(joined, isNotNull);
    expect(joined!.id, 'circle-1');
  });

  test('الاسم القصير بيتخزن؟ لأ — بيترفض', () async {
    final FakeCirclesRepository repo = FakeCirclesRepository();
    final CirclesController controller = CirclesController(repository: repo);
    addTearDown(controller.dispose);
    await controller.init();

    final bool ok = await controller.saveDisplayName('م');

    expect(ok, isFalse);
    expect(repo.displayNameValue, isEmpty);
  });
}
