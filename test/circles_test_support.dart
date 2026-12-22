import 'dart:async';

import 'package:reda/features/circles/circle_models.dart';
import 'package:reda/features/circles/circles_repository.dart';

/// مستودع وهمي بيحاكي عقد السيرفر بالظبط:
/// الحجز عملية ذرّية — الجزء المحجوز مستحيل يتحجز تاني.
class FakeCirclesRepository implements CirclesRepository {
  FakeCirclesRepository({this.offline = false, this.displayNameValue = ''});

  bool offline;
  String displayNameValue;
  final Map<String, Map<int, JuzSlot>> claims = <String, Map<int, JuzSlot>>{};
  final Map<String, String> names = <String, String>{};
  final Map<String, String> codes = <String, String>{};
  int createCalls = 0;
  int claimAttempts = 0;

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
    return 'uid-me';
  }

  @override
  Future<String> displayName() async => displayNameValue;

  @override
  Future<void> setDisplayName(String name) async {
    displayNameValue = name.trim();
  }

  @override
  Future<Circle> createCircle({required String name, required String displayName}) async {
    _checkOnline();
    createCalls++;
    final String id = 'circle-$createCalls';
    names[id] = name.trim();
    codes[id] = 'ABC234';
    claims[id] = <int, JuzSlot>{};
    return Circle(id: id, name: name.trim(), createdBy: 'uid-me', slots: Circle.emptySlots());
  }

  @override
  Future<Circle> joinByCode({required String code, required String displayName}) async {
    _checkOnline();
    final String normalized = code.trim().toUpperCase();
    if (normalized != 'ABC234') {
      throw CirclesException(CirclesError.invalidCode);
    }
    claims.putIfAbsent('circle-1', () => <int, JuzSlot>{});
    return _circle('circle-1');
  }

  @override
  Future<String?> inviteCode(String circleId) async => codes[circleId];

  @override
  Stream<CircleSnapshot> watchCircle(String circleId) async* {
    yield CircleSnapshot(_circle(circleId), fromCache: offline);
  }

  @override
  Stream<List<CircleSummary>> watchMyCircles() async* {
    yield <CircleSummary>[
      for (final String id in claims.keys)
        CircleSummary(
          id: id,
          name: names[id] ?? '',
          completed: claims[id]!.values.where((JuzSlot s) => s.state == JuzState.done).length,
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
      ownerUid: 'uid-me',
      ownerName: displayName,
    );
  }

  @override
  Future<void> releaseJuz({required String circleId, required int number}) async {
    _checkOnline();
    final Map<int, JuzSlot> map = claims.putIfAbsent(circleId, () => <int, JuzSlot>{});
    final JuzSlot? slot = map[number];
    if (slot == null) {
      throw CirclesException(CirclesError.notFound);
    }
    if (slot.ownerUid != 'uid-me') {
      throw CirclesException(CirclesError.notOwner);
    }
    map.remove(number);
  }

  @override
  Future<void> markJuzDone({required String circleId, required int number}) async {
    _checkOnline();
    final Map<int, JuzSlot> map = claims.putIfAbsent(circleId, () => <int, JuzSlot>{});
    final JuzSlot? slot = map[number];
    if (slot == null) {
      throw CirclesException(CirclesError.notFound);
    }
    if (slot.ownerUid != 'uid-me') {
      throw CirclesException(CirclesError.notOwner);
    }
    map[number] = JuzSlot(
      number: number,
      state: JuzState.done,
      ownerUid: slot.ownerUid,
      ownerName: slot.ownerName,
    );
  }

  @override
  Future<Circle> startNewCircle({
    required String previousCircleId,
    required String displayName,
  }) async {
    _checkOnline();
    return createCircle(name: names[previousCircleId] ?? '', displayName: displayName);
  }

  Circle _circle(String id) {
    final Map<int, JuzSlot> map = claims[id] ?? <int, JuzSlot>{};
    return Circle(
      id: id,
      name: names[id] ?? '',
      createdBy: 'uid-me',
      slots: List<JuzSlot>.generate(
        kTotalJuz,
        (int index) => map[index + 1] ?? JuzSlot(number: index + 1, state: JuzState.available),
        growable: false,
      ),
    );
  }
}
