import 'package:flutter_test/flutter_test.dart';
import 'package:reda/features/circles/circle_models.dart';
import 'package:reda/features/circles/circles_controller.dart';

import 'circles_test_support.dart';

/// بيفتح حلقة صاحبها هو اللي بيعمل الاختبار.
Future<CirclesController> openOwnCircle(FakeCirclesRepository repo, {String name = 'ختمة رمضان'}) async {
  final CirclesController controller = CirclesController(repository: repo);
  await controller.init();
  final Circle? created = await controller.createCircle(name);
  await controller.openCircle(created!.id);
  await Future<void>.delayed(Duration.zero);
  return controller;
}

/// بيفتح حلقة عضو عادي فيها (صاحبها حد تاني).
Future<CirclesController> openJoinedCircle(FakeCirclesRepository repo) async {
  final CirclesController controller = CirclesController(repository: repo);
  await controller.init();
  final Circle? joined = await controller.joinByCode('ABC234');
  await controller.openCircle(joined!.id);
  await Future<void>.delayed(Duration.zero);
  return controller;
}

/// بيمشي الوقت بمقدار محدود بدل pumpAndSettle: الشاشة فيها مؤشرات تحميل
/// مش بتخلص، و pumpAndSettle بيستنى للأبد على حاجة زي دي.
void main() {
  group('الخروج من الحلقة', () {
    test('صاحب الحلقة مش بينفع يخرج، ورسالة تقوله يحذفها بدل كده', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openOwnCircle(repo);
      addTearDown(controller.dispose);

      final bool left = await controller.leaveCircle();

      expect(left, isFalse);
      expect(controller.errorMessage, contains('احذف الحلقة'));
      expect(repo.members['circle-1'], contains('uid-me'));
      expect(repo.index['uid-me'], contains('circle-1'));
    });

    test('العضو لما يخرج: أجزاءه اللي لسه مقراهاش بترجع متاحة، والمكتملة بتفضل', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openJoinedCircle(repo);
      addTearDown(controller.dispose);

      await controller.claim(5);
      await controller.claim(6);
      await controller.markDone(const JuzSlot(number: 6, state: JuzState.reading));
      expect(repo.claims['circle-1']![5]!.state, JuzState.reading);
      expect(repo.claims['circle-1']![6]!.state, JuzState.done);

      final bool left = await controller.leaveCircle();

      expect(left, isTrue);
      expect(repo.claims['circle-1']!.containsKey(5), isFalse,
          reason: 'الجزء اللي كان قيد القراءة لازم يرجع متاح لحد تاني');
      expect(repo.claims['circle-1']![6]!.state, JuzState.done,
          reason: 'القراءة اللي خلصت حصلت فعلاً، فتفضل محسوبة في الختمة');
      expect(repo.members['circle-1'], isNot(contains('uid-me')));
      expect(controller.circle, isNull);
    });

    test('بعد الخروج الحلقة بتختفي من «حلقاتي»', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openJoinedCircle(repo);
      await controller.leaveCircle();
      controller.dispose();

      final CirclesController fresh = CirclesController(repository: repo);
      addTearDown(fresh.dispose);
      await fresh.init();

      expect(fresh.myCircles, isEmpty);
    });

    test('الخروج بيحتفظ بالحلقة عند باقي الأعضاء', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openJoinedCircle(repo);
      addTearDown(controller.dispose);
      repo.index['uid-owner'] = <String>{'circle-1'};

      await controller.leaveCircle();

      expect(repo.members['circle-1'], contains('uid-owner'));
      expect(repo.index['uid-owner'], contains('circle-1'));
      expect(repo.claims.containsKey('circle-1'), isTrue);
    });
  });

  group('حذف الحلقة', () {
    test('صاحب الحلقة لما يحذفها بتتشال من قايمة كل الأعضاء ومن القاعدة', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openOwnCircle(repo);
      addTearDown(controller.dispose);

      // عضو تاني انضم بكود الدعوة.
      repo.members['circle-1']!.add('uid-ahmed');
      repo.memberNames['uid-ahmed'] = 'أحمد';
      repo.index['uid-ahmed'] = <String>{'circle-1'};
      repo.claims['circle-1']![3] = const JuzSlot(
        number: 3,
        state: JuzState.reading,
        ownerUid: 'uid-ahmed',
        ownerName: 'أحمد',
      );

      final bool deleted = await controller.deleteCircle();

      expect(deleted, isTrue);
      expect(repo.index['uid-ahmed'], isNot(contains('circle-1')),
          reason: 'العضو مش المفروض يفضل شايف حلقة ميتة في حلقاتي');
      expect(repo.index['uid-me'], isNot(contains('circle-1')));
      expect(repo.claims.containsKey('circle-1'), isFalse);
      expect(repo.codes.containsKey('circle-1'), isFalse);
      expect(repo.members.containsKey('circle-1'), isFalse);
      expect(controller.circle, isNull);
    });

    test('اللي مش صاحب الحلقة مش بيقدر يحذفها', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openJoinedCircle(repo);
      addTearDown(controller.dispose);

      final bool deleted = await controller.deleteCircle();

      expect(deleted, isFalse);
      expect(controller.errorMessage, isNotEmpty);
      expect(repo.claims.containsKey('circle-1'), isTrue);
      expect(repo.members['circle-1'], contains('uid-me'));
    });

    test('من غير نت الحذف بيرجع فشل برسالة صريحة، مش نجاح', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openOwnCircle(repo);
      addTearDown(controller.dispose);
      repo.offline = true;

      final bool deleted = await controller.deleteCircle();

      expect(deleted, isFalse);
      expect(controller.errorMessage, contains('مفيش اتصال'));
      expect(repo.claims.containsKey('circle-1'), isTrue);
    });
  });

  group('شيل عضو', () {
    test('صاحب الحلقة بيشيل عضو: حجزه بيرجع متاح، وقرايته اللي خلصت بتفضل', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openOwnCircle(repo);
      addTearDown(controller.dispose);

      repo.members['circle-1']!.add('uid-ahmed');
      repo.memberNames['uid-ahmed'] = 'أحمد';
      repo.index['uid-ahmed'] = <String>{'circle-1'};
      repo.claims['circle-1']![4] = const JuzSlot(
        number: 4,
        state: JuzState.reading,
        ownerUid: 'uid-ahmed',
        ownerName: 'أحمد',
      );
      repo.claims['circle-1']![7] = const JuzSlot(
        number: 7,
        state: JuzState.done,
        ownerUid: 'uid-ahmed',
        ownerName: 'أحمد',
      );

      final bool removed = await controller.removeMember('uid-ahmed');

      expect(removed, isTrue);
      expect(repo.claims['circle-1']!.containsKey(4), isFalse);
      expect(repo.claims['circle-1']![7]!.state, JuzState.done);
      expect(repo.members['circle-1'], isNot(contains('uid-ahmed')));
      expect(repo.index['uid-ahmed'], isNot(contains('circle-1')));
    });

    test('اللي مش صاحب الحلقة مش بيقدر يشيل حد', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openJoinedCircle(repo);
      addTearDown(controller.dispose);

      final bool removed = await controller.removeMember('uid-owner');

      expect(removed, isFalse);
      expect(repo.members['circle-1'], contains('uid-owner'));
    });

    test('صاحب الحلقة مش بيشيل نفسه — بيحذف الحلقة بدل كده', () async {
      final FakeCirclesRepository repo = FakeCirclesRepository(displayNameValue: 'محمد');
      final CirclesController controller = await openOwnCircle(repo);
      addTearDown(controller.dispose);

      final bool removed = await controller.removeMember('uid-me');

      expect(removed, isFalse);
      expect(repo.members['circle-1'], contains('uid-me'));
      expect(controller.errorMessage, isNotEmpty);
    });
  });

  group('الجزء اللي صاحبه خرج', () {
    test('بيتعرض إن صاحبه خرج من الحلقة', () {
      const Circle circle = Circle(
        id: 'c',
        name: 'ختمة',
        createdBy: 'uid-owner',
        slots: <JuzSlot>[],
        members: <CircleMember>[
          CircleMember(uid: 'uid-owner', name: 'محمد', isOwner: true),
        ],
      );

      const JuzSlot orphan = JuzSlot(
        number: 7,
        state: JuzState.done,
        ownerUid: 'uid-ahmed',
        ownerName: 'أحمد',
      );
      const JuzSlot mine = JuzSlot(
        number: 8,
        state: JuzState.done,
        ownerUid: 'uid-owner',
        ownerName: 'محمد',
      );

      expect(circle.juzOwnerLeft(orphan), isTrue);
      expect(circle.juzOwnerLeft(mine), isFalse);
    });

    test('الحلقة بتعرف صاحبها', () {
      const Circle circle = Circle(
        id: 'c',
        name: 'ختمة',
        createdBy: 'uid-owner',
        slots: <JuzSlot>[],
      );

      expect(circle.isOwner('uid-owner'), isTrue);
      expect(circle.isOwner('uid-other'), isFalse);
      expect(circle.isOwner(null), isFalse);
    });
  });
}
