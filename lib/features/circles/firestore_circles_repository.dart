/// التنفيذ الحقيقي للحلقات على Firebase: Firestore للمزامنة، والمصادقة المجهولة
/// لمعرفة مين صاحب كل جزء من غير أي شاشة تسجيل دخول.
library;

import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'circle_models.dart';
import 'circles_repository.dart';
import 'invite_code.dart';

/// مفتاح اسم العرض المحفوظ على الجهاز.
const String kDisplayNameKey = 'reda.circles.displayName';

/// تنفيذ [CirclesRepository] على Cloud Firestore.
class FirestoreCirclesRepository implements CirclesRepository {
  FirestoreCirclesRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    Random? random,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _random = random ?? Random.secure();

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final Random _random;

  String? _uid;

  CollectionReference<Map<String, dynamic>> get _circles => _db.collection('circles');

  @override
  Future<String> ensureSignedIn() async {
    final String? existing = _uid ?? _auth.currentUser?.uid;
    if (existing != null) {
      _uid = existing;
      return existing;
    }
    try {
      final UserCredential credential = await _auth.signInAnonymously();
      final String? uid = credential.user?.uid;
      if (uid == null) {
        throw CirclesException(CirclesError.unknown, detail: 'no uid after anonymous sign-in');
      }
      _uid = uid;
      return uid;
    } on FirebaseAuthException catch (error) {
      throw _mapAuthError(error);
    }
  }

  @override
  Future<String> displayName() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString(kDisplayNameKey) ?? '';
  }

  @override
  Future<void> setDisplayName(String name) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(kDisplayNameKey, name.trim());
  }

  @override
  Future<Circle> createCircle({required String name, required String displayName}) async {
    final String uid = await ensureSignedIn();
    final String trimmed = name.trim();
    try {
      // الترتيب مهم: الحلقة، وبعدها كود الدعوة، وبعدها العضوية، وبعدها سجل المستخدم.
      // القواعد على السيرفر بتتحقق من كل خطوة، فمينفعش نعملهم في دفعة واحدة.
      final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc();
      await circleRef.set(<String, dynamic>{
        'name': trimmed,
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      final String code = await _writeInviteCode(circleRef.id, uid);

      await circleRef.collection('members').doc(uid).set(<String, dynamic>{
        'uid': uid,
        'name': displayName.trim(),
        'code': code,
        'joinedAt': FieldValue.serverTimestamp(),
      });

      await _writeUserIndex(uid, circleRef.id, trimmed);

      return Circle(
        id: circleRef.id,
        name: trimmed,
        createdBy: uid,
        slots: Circle.emptySlots(),
      );
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<Circle> joinByCode({required String code, required String displayName}) async {
    final String uid = await ensureSignedIn();
    final String normalized = normalizeInviteCode(code);
    if (!isValidInviteCode(normalized)) {
      throw CirclesException(CirclesError.invalidCode);
    }
    try {
      final DocumentSnapshot<Map<String, dynamic>> codeDoc =
          await _db.collection('inviteCodes').doc(normalized).get();
      if (!codeDoc.exists) {
        throw CirclesException(CirclesError.invalidCode);
      }
      final String? circleId = codeDoc.data()?['circleId'] as String?;
      if (circleId == null) {
        throw CirclesException(CirclesError.invalidCode);
      }

      final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);
      final DocumentSnapshot<Map<String, dynamic>> circleDoc = await circleRef.get();
      if (!circleDoc.exists) {
        throw CirclesException(CirclesError.notFound);
      }

      await circleRef.collection('members').doc(uid).set(<String, dynamic>{
        'uid': uid,
        'name': displayName.trim(),
        'code': normalized,
        'joinedAt': FieldValue.serverTimestamp(),
      });

      await _writeUserIndex(uid, circleId, (circleDoc.data()?['name'] as String?) ?? '');

      final Circle circle = await _readCircle(circleId, uid);
      return circle;
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Stream<CircleSnapshot> watchCircle(String circleId) {
    final StreamController<CircleSnapshot> controller =
        StreamController<CircleSnapshot>.broadcast();
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);

    String name = '';
    String createdBy = '';
    bool exists = false;
    bool fromCache = false;
    Map<String, String> memberNames = <String, String>{};
    Map<int, JuzSlot> claimed = <int, JuzSlot>{};
    final List<StreamSubscription<dynamic>> subs = <StreamSubscription<dynamic>>[];

    void emit() {
      if (!exists || controller.isClosed) {
        return;
      }
      final List<CircleMember> members = <CircleMember>[
        for (final MapEntry<String, String> entry in memberNames.entries)
          CircleMember(uid: entry.key, name: entry.value, isOwner: entry.key == createdBy),
      ]..sort((CircleMember a, CircleMember b) {
          if (a.isOwner != b.isOwner) {
            return a.isOwner ? -1 : 1;
          }
          return a.name.compareTo(b.name);
        });
      controller.add(CircleSnapshot(
        Circle(
          id: circleId,
          name: name,
          createdBy: createdBy,
          memberCount: members.length,
          members: members,
          slots: List<JuzSlot>.generate(kTotalJuz, (int index) {
            final int number = index + 1;
            return claimed[number] ??
                JuzSlot(number: number, state: JuzState.available);
          }, growable: false),
        ),
        fromCache: fromCache,
      ));
    }

    subs.add(circleRef.snapshots(includeMetadataChanges: true).listen(
      (DocumentSnapshot<Map<String, dynamic>> snap) {
        exists = snap.exists;
        fromCache = snap.metadata.isFromCache;
        final Map<String, dynamic>? data = snap.data();
        if (data != null) {
          name = (data['name'] as String?) ?? '';
          createdBy = (data['createdBy'] as String?) ?? '';
        }
        emit();
      },
      onError: (Object error) {
        if (!controller.isClosed) {
          controller.addError(error is FirebaseException ? _mapError(error) : error);
        }
      },
    ));

    subs.add(circleRef.collection('members').snapshots().listen(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        memberNames = <String, String>{
          for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
            doc.id: (doc.data()['name'] as String?) ?? '',
        };
        emit();
      },
      onError: (Object error) {
        if (!controller.isClosed) {
          controller.addError(error is FirebaseException ? _mapError(error) : error);
        }
      },
    ));

    subs.add(circleRef.collection('juz').snapshots().listen(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        claimed = <int, JuzSlot>{
          for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
            if (int.tryParse(doc.id) != null)
              int.parse(doc.id): _slotFromDoc(int.parse(doc.id), doc.data()),
        };
        if (snap.metadata.isFromCache) {
          fromCache = true;
        }
        emit();
      },
      onError: (Object error) {
        if (!controller.isClosed) {
          controller.addError(error is FirebaseException ? _mapError(error) : error);
        }
      },
    ));

    controller.onCancel = () async {
      for (final StreamSubscription<dynamic> sub in subs) {
        await sub.cancel();
      }
    };

    return controller.stream;
  }

  @override
  Stream<List<CircleSummary>> watchMyCircles() async* {
    final String uid = await ensureSignedIn();
    yield* _db
        .collection('users')
        .doc(uid)
        .collection('circles')
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) {
      final List<CircleSummary> list = snap.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
        final Map<String, dynamic> data = doc.data();
        final int completed = (data['completed'] as num?)?.toInt() ?? 0;
        return CircleSummary(
          id: doc.id,
          name: (data['name'] as String?) ?? '',
          completed: completed,
          isComplete: completed >= kTotalJuz,
        );
      }).toList()
        ..sort((CircleSummary a, CircleSummary b) => a.name.compareTo(b.name));
      return list;
    });
  }

  @override
  Future<void> claimJuz({
    required String circleId,
    required int number,
    required String displayName,
  }) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> ref =
        _circles.doc(circleId).collection('juz').doc('$number');
    try {
      // المعاملة دي هي اللي بتمنع إن اتنين ياخدوا نفس الجزء: القارئ بيلاقي
      // المستند مش موجود، والكتابة بتفشل لو حد تاني كتبه في نفس اللحظة.
      await _db.runTransaction<void>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(ref);
        if (snap.exists) {
          throw CirclesException(CirclesError.alreadyClaimed);
        }
        tx.set(ref, <String, dynamic>{
          'number': number,
          'ownerUid': uid,
          'ownerName': displayName.trim(),
          'state': 'reading',
          'claimedAt': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<void> releaseJuz({required String circleId, required int number}) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> ref =
        _circles.doc(circleId).collection('juz').doc('$number');
    try {
      await _db.runTransaction<void>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(ref);
        if (!snap.exists) {
          return;
        }
        if (snap.data()?['ownerUid'] != uid) {
          throw CirclesException(CirclesError.notOwner);
        }
        tx.delete(ref);
      });
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<void> markJuzDone({required String circleId, required int number}) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> ref =
        _circles.doc(circleId).collection('juz').doc('$number');
    try {
      await _db.runTransaction<void>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(ref);
        if (!snap.exists) {
          throw CirclesException(CirclesError.notFound);
        }
        if (snap.data()?['ownerUid'] != uid) {
          throw CirclesException(CirclesError.notOwner);
        }
        if (snap.data()?['state'] == 'done') {
          return;
        }
        tx.update(ref, <String, dynamic>{
          'state': 'done',
          'doneAt': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<String?> inviteCode(String circleId) async {
    await ensureSignedIn();
    try {
      final QuerySnapshot<Map<String, dynamic>> snap = await _db
          .collection('inviteCodes')
          .where('circleId', isEqualTo: circleId)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) {
        return null;
      }
      return snap.docs.first.id;
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<Circle> startNewCircle({
    required String previousCircleId,
    required String displayName,
  }) async {
    final Circle previous = await _readCircle(previousCircleId, await ensureSignedIn());
    return createCircle(name: previous.name, displayName: displayName);
  }

  @override
  Future<void> leaveCircle(String circleId) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);
    try {
      final DocumentSnapshot<Map<String, dynamic>> circleDoc = await circleRef.get();
      if (!circleDoc.exists) {
        throw CirclesException(CirclesError.notFound);
      }
      // صاحب الحلقة مش بيخرج منها: لو خرج، الحلقة تفضل من غير حد يقدر يحذفها.
      if (circleDoc.data()?['createdBy'] == uid) {
        throw CirclesException(CirclesError.ownerMustDelete);
      }
      await _releaseUnfinished(circleRef, uid);
      await _db.collection('users').doc(uid).collection('circles').doc(circleId).delete();
      await circleRef.collection('members').doc(uid).delete();
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<void> deleteCircle(String circleId) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);
    try {
      final DocumentSnapshot<Map<String, dynamic>> circleDoc = await circleRef.get();
      if (!circleDoc.exists) {
        throw CirclesException(CirclesError.notFound);
      }
      if (circleDoc.data()?['createdBy'] != uid) {
        throw CirclesException(CirclesError.notOwner);
      }

      final QuerySnapshot<Map<String, dynamic>> members =
          await circleRef.collection('members').get();

      // الترتيب مقصود: كل خطوة بتتنفّذ والقواعد لسه شايفة الحلقة والأعضاء.
      // لو مسحنا الحلقة الأول، كل اللي بعدها هيترفض، وهتفضل حلقات ميتة في
      // قوايم الأعضاء ومستندات يتيمة في القاعدة.
      for (final QueryDocumentSnapshot<Map<String, dynamic>> member in members.docs) {
        await _db.collection('users').doc(member.id).collection('circles').doc(circleId).delete();
      }

      final QuerySnapshot<Map<String, dynamic>> juz = await circleRef.collection('juz').get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in juz.docs) {
        await doc.reference.delete();
      }

      for (final QueryDocumentSnapshot<Map<String, dynamic>> member in members.docs) {
        await member.reference.delete();
      }

      final String? code = await inviteCode(circleId);
      if (code != null) {
        await _db.collection('inviteCodes').doc(code).delete();
      }

      await circleRef.delete();
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<void> removeMember({required String circleId, required String memberUid}) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);
    try {
      final DocumentSnapshot<Map<String, dynamic>> circleDoc = await circleRef.get();
      if (!circleDoc.exists) {
        throw CirclesException(CirclesError.notFound);
      }
      if (circleDoc.data()?['createdBy'] != uid) {
        throw CirclesException(CirclesError.notOwner);
      }
      if (memberUid == uid) {
        throw CirclesException(CirclesError.notAllowed);
      }
      await _releaseUnfinished(circleRef, memberUid);
      await _db.collection('users').doc(memberUid).collection('circles').doc(circleId).delete();
      await circleRef.collection('members').doc(memberUid).delete();
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  /// بترجع الأجزاء اللي الشخص ده حجزها ولسه ما خلصهاش.
  ///
  /// القرار: الجزء اللي «قيد القراءة» بيرجع متاح لحد تاني، عشان الختمة تقدر
  /// تخلص. الجزء اللي «مكتمل» بيفضل محسوب باسم صاحبه، لأن قراءته حصلت فعلاً
  /// ومش من العدل نشيلها من التقدّم. اللي بيمشي هو حق الحجز، مش القراءة.
  Future<void> _releaseUnfinished(
    DocumentReference<Map<String, dynamic>> circleRef,
    String memberUid,
  ) async {
    final QuerySnapshot<Map<String, dynamic>> mine = await circleRef
        .collection('juz')
        .where('ownerUid', isEqualTo: memberUid)
        .get();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in mine.docs) {
      if (doc.data()['state'] == 'done') {
        continue;
      }
      await doc.reference.delete();
    }
  }

  /// بيكتب كود دعوة للحلقة، ولو الكود محجوز بيجرّب كود تاني.
  Future<String> _writeInviteCode(String circleId, String uid) async {
    for (int attempt = 0; attempt < 5; attempt++) {
      final String code = generateInviteCode(_random);
      try {
        await _db.collection('inviteCodes').doc(code).set(<String, dynamic>{
          'code': code,
          'circleId': circleId,
          'createdBy': uid,
        });
        return code;
      } on FirebaseException catch (error) {
        // already-exists معناها إن الكود محجوز، فبنجرّب واحد تاني.
        if (error.code != 'already-exists') {
          rethrow;
        }
      }
    }
    throw CirclesException(CirclesError.unknown, detail: 'could not allocate an invite code');
  }

  Future<void> _writeUserIndex(String uid, String circleId, String name) async {
    await _db.collection('users').doc(uid).collection('circles').doc(circleId).set(
      <String, dynamic>{'circleId': circleId, 'name': name, 'joinedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
  }

  Future<Circle> _readCircle(String circleId, String uid) async {
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);
    final DocumentSnapshot<Map<String, dynamic>> circleDoc = await circleRef.get();
    if (!circleDoc.exists) {
      throw CirclesException(CirclesError.notFound);
    }
    final QuerySnapshot<Map<String, dynamic>> juz = await circleRef.collection('juz').get();
    final QuerySnapshot<Map<String, dynamic>> members = await circleRef.collection('members').get();
    final Map<int, JuzSlot> claimed = <int, JuzSlot>{
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in juz.docs)
        if (int.tryParse(doc.id) != null)
          int.parse(doc.id): _slotFromDoc(int.parse(doc.id), doc.data()),
    };
    return Circle(
      id: circleId,
      name: (circleDoc.data()?['name'] as String?) ?? '',
      createdBy: (circleDoc.data()?['createdBy'] as String?) ?? '',
      memberCount: members.docs.length,
      members: <CircleMember>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in members.docs)
          CircleMember(
            uid: doc.id,
            name: (doc.data()['name'] as String?) ?? '',
            isOwner: doc.id == (circleDoc.data()?['createdBy'] as String?),
          ),
      ],
      slots: List<JuzSlot>.generate(
        kTotalJuz,
        (int index) => claimed[index + 1] ??
            JuzSlot(number: index + 1, state: JuzState.available),
        growable: false,
      ),
    );
  }

  JuzSlot _slotFromDoc(int number, Map<String, dynamic> data) {
    final String state = (data['state'] as String?) ?? 'reading';
    return JuzSlot(
      number: number,
      state: switch (state) {
        'done' => JuzState.done,
        'reading' => JuzState.reading,
        _ => JuzState.reading,
      },
      ownerUid: data['ownerUid'] as String?,
      ownerName: data['ownerName'] as String?,
    );
  }

  CirclesException _mapError(FirebaseException error) {
    final String code = error.code;
    if (code == 'unavailable' || code == 'deadline-exceeded' || code == 'network-request-failed') {
      return CirclesException(CirclesError.offline, detail: code);
    }
    if (code == 'permission-denied') {
      return CirclesException(CirclesError.permissionDenied, detail: error.message);
    }
    if (code == 'already-exists' || code == 'aborted') {
      return CirclesException(CirclesError.alreadyClaimed, detail: code);
    }
    if (code == 'not-found') {
      return CirclesException(CirclesError.notFound, detail: code);
    }
    return CirclesException(CirclesError.unknown, detail: '$code ${error.message ?? ''}');
  }

  CirclesException _mapAuthError(FirebaseAuthException error) {
    if (error.code == 'network-request-failed') {
      return CirclesException(CirclesError.offline, detail: error.code);
    }
    return CirclesException(CirclesError.unknown, detail: '${error.code} ${error.message ?? ''}');
  }
}

/// نسخة بديلة بتستخدم لما Firebase ما يكونش متاح على الجهاز.
///
/// بترفض العمليات برسالة «مفيش اتصال» بدل ما تدّعي نجاح، وبترجع قوائم فاضية.
class UnavailableCirclesRepository implements CirclesRepository {
  const UnavailableCirclesRepository();

  Never _offline() => throw CirclesException(CirclesError.offline);

  @override
  Future<String> ensureSignedIn() async => _offline();

  @override
  Future<String> displayName() async => '';

  @override
  Future<void> setDisplayName(String name) async {}

  @override
  Future<Circle> createCircle({required String name, required String displayName}) async => _offline();

  @override
  Future<Circle> joinByCode({required String code, required String displayName}) async => _offline();

  @override
  Stream<CircleSnapshot> watchCircle(String circleId) => const Stream<CircleSnapshot>.empty();

  @override
  Stream<List<CircleSummary>> watchMyCircles() => Stream<List<CircleSummary>>.value(const <CircleSummary>[]);

  @override
  Future<void> claimJuz({
    required String circleId,
    required int number,
    required String displayName,
  }) async =>
      _offline();

  @override
  Future<void> releaseJuz({required String circleId, required int number}) async => _offline();

  @override
  Future<void> markJuzDone({required String circleId, required int number}) async => _offline();

  @override
  Future<String?> inviteCode(String circleId) async => null;

  @override
  Future<Circle> startNewCircle({
    required String previousCircleId,
    required String displayName,
  }) async =>
      _offline();

  @override
  Future<void> leaveCircle(String circleId) async => _offline();

  @override
  Future<void> deleteCircle(String circleId) async => _offline();

  @override
  Future<void> removeMember({required String circleId, required String memberUid}) async =>
      _offline();
}
