import 'dart:async';

import 'package:reda/features/circles/circle_models.dart';
import 'package:reda/features/circles/circles_repository.dart';

/// مستودع وهمي بيحاكي عقد السيرفر بالظبط:
/// الحجز عملية ذرّية — الجزء المحجوز مستحيل يتحجز تاني.
///
/// وبيمحاكي كمان الخروج والحذف والشيل بنفس ترتيب التنفيذ الحقيقي:
/// الأجزاء اللي لسه مقراهاش بترجع متاحة، والمكتملة بتفضل محسوبة،
/// وسجل الحلقة بيتشال من قايمة كل عضو.
class FakeCirclesRepository implements CirclesRepository {
  FakeCirclesRepository({this.offline = false, this.displayNameValue = ''});

  bool offline;
  String displayNameValue;

  /// لما بتتحط، watchCircle بيبعت السلسلة دي بالظبط بدل اللقطة الواحدة،
  /// عشان نجرّب الترتيب الحقيقي: الكاش الأول وبعده السيرفر.
  List<CircleSnapshot>? circleSnapshots;

  /// خطأ بيتحط في مسار قايمة «ختماتي» بدل ما تيجي.
  Object? myCirclesError;

  /// خطأ بيتحط في مسار قايمة الختمات المفتوحة بدل ما تيجي.
  Object? openCirclesError;

  /// الـuid بتاع اللي بيعمل الاختبار. بيتغيّر عشان نجرّب أكتر من شخص.
  String me = 'uid-me';

  final Map<String, Map<int, JuzSlot>> claims = <String, Map<int, JuzSlot>>{};
  final Map<String, String> names = <String, String>{};
  final Map<String, String> codes = <String, String>{};

  /// صاحب كل حلقة.
  final Map<String, String> owners = <String, String>{};

  /// أعضاء كل حلقة.
  final Map<String, Set<String>> members = <String, Set<String>>{};

  /// سجل «حلقاتي» لكل مستخدم.
  final Map<String, Set<String>> index = <String, Set<String>>{};

  /// أسماء الأعضاء، عشان الشاشة تعرض أسماء حقيقية.
  final Map<String, String> memberNames = <String, String>{};

  /// عدد الختمات الكاملة في كل ختمة.
  final Map<String, int> khatmas = <String, int>{};

  /// هل الختمة عامة؟
  final Map<String, bool> visibility = <String, bool>{};

  /// رقم الجولة الحالية في كل ختمة.
  final Map<String, int> rounds = <String, int>{};

  int createCalls = 0;
  int claimAttempts = 0;
  int leaveCalls = 0;
  int deleteCalls = 0;
  int removeCalls = 0;

  /// لما بتتحط، كل حجز بيستنى لحد ما تتفتح — عشان نحاكي اتنين بيدوسوا في نفس اللحظة.
  Completer<void>? raceGate;

  void _checkOnline() {
    if (offline) {
      throw CirclesException(CirclesError.offline);
    }
  }

  @override
  Future<String> ensureSignedIn() async {
    _checkOnline();
    return me;
  }

  @override
  Future<String> displayName() async => displayNameValue;

  @override
  Future<void> setDisplayName(String name) async {
    displayNameValue = name.trim();
  }

  @override
  Future<Circle> createCircle({
    required String name,
    required String displayName,
    bool isPublic = false,
  }) async {
    _checkOnline();
    createCalls++;
    final String id = 'circle-$createCalls';
    names[id] = name.trim();
    codes[id] = 'ABC234';
    claims[id] = <int, JuzSlot>{};
    owners[id] = me;
    members[id] = <String>{me};
    memberNames[me] = displayName.trim();
    visibility[id] = isPublic;
    khatmas[id] = 0;
    rounds[id] = 1;
    index.putIfAbsent(me, () => <String>{}).add(id);
    return Circle(
      id: id,
      name: name.trim(),
      createdBy: me,
      slots: Circle.emptySlots(),
      visibility: isPublic ? CircleVisibility.public : CircleVisibility.private,
    );
  }

  @override
  Future<Circle> joinByCode({required String code, required String displayName}) async {
    _checkOnline();
    final String normalized = code.trim().toUpperCase();
    if (normalized != 'ABC234') {
      throw CirclesException(CirclesError.invalidCode);
    }
    const String circleId = 'circle-1';
    claims.putIfAbsent(circleId, () => <int, JuzSlot>{});
    names.putIfAbsent(circleId, () => 'ختمة');
    codes.putIfAbsent(circleId, () => 'ABC234');
    owners.putIfAbsent(circleId, () => 'uid-owner');
    members.putIfAbsent(circleId, () => <String>{'uid-owner'}).add(me);
    memberNames[me] = displayName.trim();
    memberNames.putIfAbsent('uid-owner', () => 'صاحب الحلقة');
    index.putIfAbsent(me, () => <String>{}).add(circleId);
    return _circle(circleId);
  }

  @override
  Future<Circle> joinPublic({required String circleId, required String displayName}) async {
    _checkOnline();
    if (visibility[circleId] != true) {
      throw CirclesException(CirclesError.notPublic);
    }
    claims.putIfAbsent(circleId, () => <int, JuzSlot>{});
    members.putIfAbsent(circleId, () => <String>{owners[circleId] ?? me}).add(me);
    memberNames[me] = displayName.trim();
    index.putIfAbsent(me, () => <String>{}).add(circleId);
    return _circle(circleId);
  }

  @override
  Stream<List<CircleSummary>> watchOpenCircles() async* {
    final Object? error = openCirclesError;
    if (error != null) {
      throw error;
    }
    yield <CircleSummary>[
      for (final String id in names.keys)
        if (visibility[id] == true)
          CircleSummary(
            id: id,
            name: names[id] ?? '',
            completed: (claims[id] ?? <int, JuzSlot>{})
                .values
                .where((JuzSlot s) => s.state == JuzState.done)
                .length,
            khatmaCount: khatmas[id] ?? 0,
          ),
    ];
  }

  @override
  Future<void> setVisibility({required String circleId, required bool isPublic}) async {
    _checkOnline();
    if (owners[circleId] != me) {
      throw CirclesException(CirclesError.notOwner);
    }
    visibility[circleId] = isPublic;
  }

  @override
  Future<String?> inviteCode(String circleId) async => codes[circleId];

  @override
  Stream<CircleSnapshot> watchCircle(String circleId) async* {
    final List<CircleSnapshot>? scripted = circleSnapshots;
    if (scripted != null) {
      for (final CircleSnapshot snapshot in scripted) {
        yield snapshot;
      }
      return;
    }
    yield CircleSnapshot(_circle(circleId), fromCache: offline);
  }

  /// لقطة من الختمة دي، عشان الاختبار يبعت كاش وبعده سيرفر.
  CircleSnapshot snapshotOf(String circleId, {required bool fromCache}) =>
      CircleSnapshot(_circle(circleId), fromCache: fromCache);

  @override
  Stream<List<CircleSummary>> watchMyCircles() async* {
    final Object? error = myCirclesError;
    if (error != null) {
      throw error;
    }
    final Set<String> mine = index[me] ?? <String>{};
    yield <CircleSummary>[
      for (final String id in mine)
        CircleSummary(
          id: id,
          name: names[id] ?? '',
          completed: (claims[id] ?? <int, JuzSlot>{})
              .values
              .where((JuzSlot s) => s.state == JuzState.done)
              .length,
          khatmaCount: khatmas[id] ?? 0,
        ),
    ];
  }

  @override
  Future<void> claimJuz({
    required String circleId,
    required int number,
    required String displayName,
  }) async {
    _checkOnline();
    claimAttempts++;
    if (raceGate != null) {
      await raceGate!.future;
    }
    final Map<int, JuzSlot> map = claims.putIfAbsent(circleId, () => <int, JuzSlot>{});
    // من غير أي await بين القراءة والكتابة: ده بالظبط اللي بيعمله السيرفر.
    if (map.containsKey(number)) {
      throw CirclesException(CirclesError.alreadyClaimed);
    }
    map[number] = JuzSlot(
      number: number,
      state: JuzState.reading,
      ownerUid: me,
      ownerName: displayName,
    );
  }

  @override
  Future<void> releaseJuz({required String circleId, required JuzSlot slot}) async {
    _checkOnline();
    final Map<int, JuzSlot> map = claims.putIfAbsent(circleId, () => <int, JuzSlot>{});
    final JuzSlot? current = map[slot.number];
    if (current == null) {
      throw CirclesException(CirclesError.notFound);
    }
    if (current.ownerUid != me) {
      throw CirclesException(CirclesError.notOwner);
    }
    map.remove(slot.number);
  }

  @override
  Future<void> markJuzDone({required String circleId, required JuzSlot slot}) async {
    _checkOnline();
    final Map<int, JuzSlot> map = claims.putIfAbsent(circleId, () => <int, JuzSlot>{});
    final JuzSlot? current = map[slot.number];
    if (current == null) {
      throw CirclesException(CirclesError.notFound);
    }
    if (current.ownerUid != me) {
      throw CirclesException(CirclesError.notOwner);
    }
    map[slot.number] = JuzSlot(
      number: slot.number,
      state: JuzState.done,
      ownerUid: current.ownerUid,
      ownerName: current.ownerName,
      round: rounds[circleId] ?? 1,
    );
    // كل الـ٣٠ خلصوا: الختمة بتتحسب، والجولة الجديدة بتبدأ من الأول.
    if (map.values.where((JuzSlot s) => s.state == JuzState.done).length >= kTotalJuz) {
      khatmas[circleId] = (khatmas[circleId] ?? 0) + 1;
      rounds[circleId] = (rounds[circleId] ?? 1) + 1;
      map.clear();
    }
  }

  @override
  Future<void> leaveCircle(String circleId) async {
    _checkOnline();
    leaveCalls++;
    if (owners[circleId] == me) {
      throw CirclesException(CirclesError.ownerMustDelete);
    }
    _releaseUnfinished(circleId, me);
    index[me]?.remove(circleId);
    members[circleId]?.remove(me);
  }

  @override
  Future<void> deleteCircle(String circleId) async {
    _checkOnline();
    deleteCalls++;
    if (owners[circleId] != me) {
      throw CirclesException(CirclesError.notOwner);
    }
    for (final String uid in members[circleId] ?? <String>{}) {
      index[uid]?.remove(circleId);
    }
    members.remove(circleId);
    claims.remove(circleId);
    names.remove(circleId);
    codes.remove(circleId);
    owners.remove(circleId);
    khatmas.remove(circleId);
    visibility.remove(circleId);
    rounds.remove(circleId);
  }

  @override
  Future<void> removeMember({required String circleId, required String memberUid}) async {
    _checkOnline();
    removeCalls++;
    if (owners[circleId] != me) {
      throw CirclesException(CirclesError.notOwner);
    }
    if (memberUid == me) {
      throw CirclesException(CirclesError.notAllowed);
    }
    _releaseUnfinished(circleId, memberUid);
    index[memberUid]?.remove(circleId);
    members[circleId]?.remove(memberUid);
  }

  /// الأجزاء اللي الشخص ده حجزها ولسه ما خلصهاش. المكتملة بتفضل زي ما هي.
  void _releaseUnfinished(String circleId, String uid) {
    final Map<int, JuzSlot> map = claims[circleId] ?? <int, JuzSlot>{};
    for (final int number in map.keys.toList()) {
      final JuzSlot slot = map[number]!;
      if (slot.ownerUid == uid && slot.state != JuzState.done) {
        map.remove(number);
      }
    }
  }

  Circle _circle(String id) {
    final Map<int, JuzSlot> map = claims[id] ?? <int, JuzSlot>{};
    final String owner = owners[id] ?? me;
    final Set<String> uids = members[id] ?? <String>{owner};
    return Circle(
      id: id,
      name: names[id] ?? '',
      createdBy: owner,
      memberCount: uids.length,
      members: <CircleMember>[
        for (final String uid in uids)
          CircleMember(
            uid: uid,
            name: memberNames[uid] ?? (uid == me ? displayNameValue : 'عضو'),
            isOwner: uid == owner,
          ),
      ],
      khatmaCount: khatmas[id] ?? 0,
      round: rounds[id] ?? 1,
      visibility: visibility[id] == true ? CircleVisibility.public : CircleVisibility.private,
      slots: List<JuzSlot>.generate(
        kTotalJuz,
        (int index) => map[index + 1] ??
            JuzSlot(number: index + 1, state: JuzState.available, round: rounds[id] ?? 1),
        growable: false,
      ),
    );
  }
}
