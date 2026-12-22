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

  /// مستند الظهور: موجود بس للختمات العامة، وفيه اللي أي حد مسجل يقدر يشوفه
  /// (الاسم، عدد الختمات، والتقدّم) من غير أي بيانات عن الأعضاء.
  DocumentReference<Map<String, dynamic>> _openRef(String circleId) =>
      _db.collection('publicCircles').doc(circleId);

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
  Future<Circle> createCircle({
    required String name,
    required String displayName,
    bool isPublic = false,
  }) async {
    final String uid = await ensureSignedIn();
    final String trimmed = name.trim();
    try {
      // الترتيب مهم: الحلقة، وبعدها كود الدعوة، وبعدها العضوية، وبعدها مستند
      // الظهور لو عامة، وبعدها سجل المستخدم. القواعد على السيرفر بتتحقق من كل
      // خطوة، فمينفعش نعملهم في دفعة واحدة.
      final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc();
      await circleRef.set(<String, dynamic>{
        'name': trimmed,
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
        'visibility': isPublic ? 'public' : 'private',
        'round': 1,
        'khatmaCount': 0,
        'doneCount': 0,
      });

      final String code = await _writeInviteCode(circleRef.id, uid);

      await circleRef.collection('members').doc(uid).set(<String, dynamic>{
        'uid': uid,
        'name': displayName.trim(),
        'code': code,
        'joinedAt': FieldValue.serverTimestamp(),
      });

      if (isPublic) {
        await _openRef(circleRef.id).set(<String, dynamic>{
          'circleId': circleRef.id,
          'name': trimmed,
          'visibility': 'public',
          'round': 1,
          'done': 0,
          'khatmaCount': 0,
        });
      }

      await _writeUserIndex(uid, circleRef.id, trimmed);

      return Circle(
        id: circleRef.id,
        name: trimmed,
        createdBy: uid,
        slots: Circle.emptySlots(),
        khatmaCount: 0,
        round: 1,
        visibility: isPublic ? CircleVisibility.public : CircleVisibility.private,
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

      return await _readCircle(circleId);
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<Circle> joinPublic({required String circleId, required String displayName}) async {
    final String uid = await ensureSignedIn();
    try {
      // الختمة العامة مقروءة من مستند الظهور، لأن الحلقة نفسها للأعضاء بس.
      final DocumentSnapshot<Map<String, dynamic>> open = await _openRef(circleId).get();
      if (!open.exists) {
        throw CirclesException(CirclesError.notPublic);
      }
      final String name = (open.data()?['name'] as String?) ?? '';

      // العضوية من غير كود: القواعد بتقبلها للختمات العامة بس.
      await _circles.doc(circleId).collection('members').doc(uid).set(<String, dynamic>{
        'uid': uid,
        'name': displayName.trim(),
        'joinedAt': FieldValue.serverTimestamp(),
      });

      await _writeUserIndex(uid, circleId, name);

      return await _readCircle(circleId);
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Stream<CircleSnapshot> watchCircle(String circleId) {
    final StreamController<CircleSnapshot> controller = StreamController<CircleSnapshot>.broadcast();
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);

    String name = '';
    String createdBy = '';
    bool exists = false;
    // كل مصدر بيتابع حالته لوحده: الكاش ممكن يكون في واحد منهم بس، ولو
    // علّمنا الكل من واحد، أول لقطة من الكاش بتخلّي الختمة كلها «محفوظة»
    // ومستحيل ترجع «من السيرفر» تاني.
    bool circleFromCache = false;
    bool membersFromCache = false;
    bool juzFromCache = false;

    bool anyCached() => circleFromCache || membersFromCache || juzFromCache;
    int round = 1;
    int khatmas = 0;
    CircleVisibility visibility = CircleVisibility.private;
    Map<String, String> memberNames = <String, String>{};
    List<JuzSlot> claimed = const <JuzSlot>[];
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
      // أجزاء الجولة الحالية بس؛ جولات خلصت بتفضل محفوظة في القاعدة كتاريخ.
      final Map<int, JuzSlot> byNumber = <int, JuzSlot>{
        for (final JuzSlot slot in claimed)
          if (slot.round == round) slot.number: slot,
      };
      controller.add(CircleSnapshot(
        Circle(
          id: circleId,
          name: name,
          createdBy: createdBy,
          memberCount: members.length,
          members: members,
          khatmaCount: khatmas,
          round: round,
          visibility: visibility,
          slots: List<JuzSlot>.generate(kTotalJuz, (int index) {
            final int number = index + 1;
            return byNumber[number] ?? JuzSlot(number: number, state: JuzState.available, round: round);
          }, growable: false),
        ),
        fromCache: anyCached(),
      ));
    }

    subs.add(circleRef.snapshots(includeMetadataChanges: true).listen(
      (DocumentSnapshot<Map<String, dynamic>> snap) {
        exists = snap.exists;
        circleFromCache = snap.metadata.isFromCache;
        final Map<String, dynamic>? data = snap.data();
        if (data != null) {
          name = (data['name'] as String?) ?? '';
          createdBy = (data['createdBy'] as String?) ?? '';
          round = _round(data);
          khatmas = _int(data['khatmaCount']);
          visibility = CircleVisibility.fromStored(data['visibility']);
        }
        emit();
      },
      onError: (Object error) {
        if (!controller.isClosed) {
          controller.addError(error is FirebaseException ? _mapError(error) : error);
        }
      },
    ));

    subs.add(circleRef.collection('members').snapshots(includeMetadataChanges: true).listen(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        membersFromCache = snap.metadata.isFromCache;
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

    subs.add(circleRef.collection('juz').snapshots(includeMetadataChanges: true).listen(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        juzFromCache = snap.metadata.isFromCache;
        claimed = <JuzSlot>[
          for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
            if (int.tryParse(doc.id.split('-').last) != null) _slotFromDoc(doc.id, doc.data()),
        ];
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
    final StreamController<List<CircleSummary>> out = StreamController<List<CircleSummary>>();
    final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>> subs =
        <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
    final Map<String, CircleSummary> byId = <String, CircleSummary>{};

    void emit() {
      if (out.isClosed) {
        return;
      }
      final List<CircleSummary> list = byId.values.toList()
        ..sort((CircleSummary a, CircleSummary b) => a.name.compareTo(b.name));
      out.add(list);
    }

    void watch(String circleId) {
      subs[circleId] = _circles.doc(circleId).snapshots().listen(
        (DocumentSnapshot<Map<String, dynamic>> doc) {
          if (!doc.exists) {
            byId.remove(circleId);
            emit();
            return;
          }
          byId[circleId] = _summary(circleId, doc.data() ?? <String, dynamic>{});
          emit();
        },
        onError: (Object error) {
          // حلقة واحدة مش مقروءة مش معناها إن القايمة كلها وقعت.
          byId.remove(circleId);
          emit();
        },
      );
    }

    final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> indexSub = _db
        .collection('users')
        .doc(uid)
        .collection('circles')
        .snapshots()
        .listen(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        final Set<String> ids =
            snap.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> doc) => doc.id).toSet();
        for (final String gone in subs.keys.where((String id) => !ids.contains(id)).toList()) {
          subs.remove(gone)?.cancel();
          byId.remove(gone);
        }
        for (final String id in ids) {
          if (!subs.containsKey(id)) {
            watch(id);
          }
        }
        emit();
      },
      onError: (Object error) {
        if (!out.isClosed) {
          out.addError(error is FirebaseException ? _mapError(error) : error);
        }
      },
    );

    out.onCancel = () async {
      await indexSub.cancel();
      for (final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> sub
          in subs.values.toList()) {
        await sub.cancel();
      }
    };

    yield* out.stream;
  }

  @override
  Stream<List<CircleSummary>> watchOpenCircles() {
    // القواعد بتسمح بقراءة المستندات العامة بس، فلازم الاستعلام يفلتر عليها
    // هو كمان — القواعد مش فلتر، والاستعلام اللي ممكن يرجّع مستند مش عام بيترفض.
    return _db
        .collection('publicCircles')
        .where('visibility', isEqualTo: 'public')
        .snapshots()
        .map(
      (QuerySnapshot<Map<String, dynamic>> snap) {
        final List<CircleSummary> list = snap.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) {
              final Map<String, dynamic> data = doc.data();
              return CircleSummary(
                id: doc.id,
                name: (data['name'] as String?) ?? '',
                completed: _int(data['done']),
                khatmaCount: _int(data['khatmaCount']),
              );
            })
            .toList()
          ..sort((CircleSummary a, CircleSummary b) => a.name.compareTo(b.name));
        return list;
      },
    )
        // نفس السبب الحقيقي اللي رجع من السيرفر بيتقال زي ما هو: رفض قواعد
        // مش «مفيش نت»، والفشل ده بيتعرض للمستخدم بسبب، مش بتخمين.
        .handleError((Object error) {
          throw error is FirebaseException ? _mapError(error) : error;
        });
  }

  @override
  Future<void> claimJuz({
    required String circleId,
    required int number,
    required String displayName,
  }) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);
    try {
      // المعاملة دي هي اللي بتمنع إن اتنين ياخدوا نفس الجزء: القارئ بيلاقي
      // المستند مش موجود، والكتابة بتفشل لو حد تاني كتبه في نفس اللحظة.
      await _db.runTransaction<void>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> circleSnap = await tx.get(circleRef);
        if (!circleSnap.exists) {
          throw CirclesException(CirclesError.notFound);
        }
        final int round = _round(circleSnap.data() ?? <String, dynamic>{});
        final DocumentReference<Map<String, dynamic>> fresh =
            circleRef.collection('juz').doc('$round-$number');
        final DocumentSnapshot<Map<String, dynamic>> freshSnap = await tx.get(fresh);
        if (freshSnap.exists) {
          throw CirclesException(CirclesError.alreadyClaimed);
        }
        // الجولة الأولى فيها مستندات قديمة معرّفة بالرقم بس.
        if (round == 1) {
          final DocumentSnapshot<Map<String, dynamic>> legacy =
              await tx.get(circleRef.collection('juz').doc('$number'));
          if (legacy.exists) {
            throw CirclesException(CirclesError.alreadyClaimed);
          }
        }
        tx.set(fresh, <String, dynamic>{
          'number': number,
          'round': round,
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
  Future<void> releaseJuz({required String circleId, required JuzSlot slot}) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> ref =
        _circles.doc(circleId).collection('juz').doc(slot.id);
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
  Future<void> markJuzDone({required String circleId, required JuzSlot slot}) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);
    final DocumentReference<Map<String, dynamic>> juzRef =
        circleRef.collection('juz').doc(slot.id);
    try {
      await _db.runTransaction<void>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> circleSnap = await tx.get(circleRef);
        if (!circleSnap.exists) {
          throw CirclesException(CirclesError.notFound);
        }
        final Map<String, dynamic> data = circleSnap.data() ?? <String, dynamic>{};
        final int round = _round(data);
        final int done = _int(data['doneCount']);
        final int khatmas = _int(data['khatmaCount']);
        final bool isPublic = data['visibility'] == 'public';

        final DocumentSnapshot<Map<String, dynamic>> juzSnap = await tx.get(juzRef);
        if (!juzSnap.exists) {
          throw CirclesException(CirclesError.notFound);
        }
        final Map<String, dynamic> juz = juzSnap.data() ?? <String, dynamic>{};
        if (juz['ownerUid'] != uid) {
          throw CirclesException(CirclesError.notOwner);
        }
        if (juz['state'] == 'done') {
          return;
        }

        tx.update(juzRef, <String, dynamic>{'state': 'done', 'doneAt': FieldValue.serverTimestamp()});

        if (done + 1 >= kTotalJuz) {
          // الختمة كملت فعلاً: العدد بيزيد واحد، والجولة الجديدة بتبدأ من صفر
          // في نفس العملية، فمستحيل العدد يزيد من غير ٣٠ جزء مكتملين.
          tx.update(circleRef, <String, dynamic>{
            'doneCount': 0,
            'round': round + 1,
            'khatmaCount': khatmas + 1,
            'lastJuz': juzRef.id,
          });
          if (isPublic) {
            tx.set(
              _openRef(circleId),
              <String, dynamic>{'done': 0, 'round': round + 1, 'khatmaCount': khatmas + 1},
              SetOptions(merge: true),
            );
          }
        } else {
          tx.update(circleRef, <String, dynamic>{'doneCount': done + 1, 'lastJuz': juzRef.id});
          if (isPublic) {
            tx.set(
              _openRef(circleId),
              <String, dynamic>{'done': done + 1},
              SetOptions(merge: true),
            );
          }
        }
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
  Future<void> setVisibility({required String circleId, required bool isPublic}) async {
    final String uid = await ensureSignedIn();
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);
    try {
      await _db.runTransaction<void>((Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(circleRef);
        if (!snap.exists) {
          throw CirclesException(CirclesError.notFound);
        }
        final Map<String, dynamic> data = snap.data() ?? <String, dynamic>{};
        if (data['createdBy'] != uid) {
          throw CirclesException(CirclesError.notOwner);
        }
        tx.update(circleRef, <String, dynamic>{'visibility': isPublic ? 'public' : 'private'});
        if (isPublic) {
          tx.set(_openRef(circleId), <String, dynamic>{
            'circleId': circleId,
            'name': (data['name'] as String?) ?? '',
            'visibility': 'public',
            'round': _round(data),
            'done': _int(data['doneCount']),
            'khatmaCount': _int(data['khatmaCount']),
          });
        } else {
          tx.delete(_openRef(circleId));
        }
      });
    } on FirebaseException catch (error) {
      throw _mapError(error);
    }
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

      // مستند الظهور بيتشال قبل الحلقة، لأن القواعد بتتحقق إن الحلقة لسه موجودة.
      await _openRef(circleId).delete();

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
  /// تخلص. الجزء اللي «مكتمل» بيفضل محسوب باسم صاحبه، لأن قرايته حصلت فعلاً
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

  Future<Circle> _readCircle(String circleId) async {
    final DocumentReference<Map<String, dynamic>> circleRef = _circles.doc(circleId);
    final DocumentSnapshot<Map<String, dynamic>> circleDoc = await circleRef.get();
    if (!circleDoc.exists) {
      throw CirclesException(CirclesError.notFound);
    }
    final Map<String, dynamic> data = circleDoc.data() ?? <String, dynamic>{};
    final int round = _round(data);
    final QuerySnapshot<Map<String, dynamic>> juz = await circleRef.collection('juz').get();
    final QuerySnapshot<Map<String, dynamic>> members = await circleRef.collection('members').get();
    final Map<int, JuzSlot> current = <int, JuzSlot>{};
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in juz.docs) {
      if (int.tryParse(doc.id.split('-').last) == null) {
        continue;
      }
      final JuzSlot slot = _slotFromDoc(doc.id, doc.data());
      if (slot.round == round) {
        current[slot.number] = slot;
      }
    }
    return Circle(
      id: circleId,
      name: (data['name'] as String?) ?? '',
      createdBy: (data['createdBy'] as String?) ?? '',
      memberCount: members.docs.length,
      members: <CircleMember>[
        for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in members.docs)
          CircleMember(
            uid: doc.id,
            name: (doc.data()['name'] as String?) ?? '',
            isOwner: doc.id == (data['createdBy'] as String?),
          ),
      ],
      khatmaCount: _int(data['khatmaCount']),
      round: round,
      visibility: CircleVisibility.fromStored(data['visibility']),
      slots: List<JuzSlot>.generate(
        kTotalJuz,
        (int index) => current[index + 1] ??
            JuzSlot(number: index + 1, state: JuzState.available, round: round),
        growable: false,
      ),
    );
  }

  CircleSummary _summary(String id, Map<String, dynamic> data) => CircleSummary(
        id: id,
        name: (data['name'] as String?) ?? '',
        completed: _int(data['doneCount']),
        khatmaCount: _int(data['khatmaCount']),
      );

  JuzSlot _slotFromDoc(String docId, Map<String, dynamic> data) {
    final Object? rawNumber = data['number'];
    final int number = rawNumber is num
        ? rawNumber.toInt()
        : (int.tryParse(docId.split('-').last) ?? 0);
    final Object? rawRound = data['round'];
    final int round = rawRound is num ? rawRound.toInt() : _roundOfId(docId);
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
      docId: docId,
      round: round,
    );
  }

  int _roundOfId(String docId) {
    final int dash = docId.indexOf('-');
    if (dash <= 0) {
      return 1;
    }
    return int.tryParse(docId.substring(0, dash)) ?? 1;
  }

  int _round(Map<String, dynamic> data) {
    final Object? value = data['round'];
    return value is num ? value.toInt() : 1;
  }

  int _int(Object? value) => value is num ? value.toInt() : 0;

  CirclesException _mapError(FirebaseException error) {
    final String code = error.code;
    if (code == 'unavailable' || code == 'deadline-exceeded' || code == 'network-request-failed') {
      return CirclesException(CirclesError.offline, detail: code);
    }
    if (code == 'permission-denied') {
      return CirclesException(CirclesError.permissionDenied, detail: error.message);
    }
    if (code == 'unauthenticated' || code == 'invalid-credential' || code == 'user-disabled') {
      return CirclesException(CirclesError.auth, detail: code);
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
    if (error.code == 'operation-not-allowed' ||
        error.code == 'invalid-api-key' ||
        error.code == 'app-not-authorized') {
      return CirclesException(CirclesError.auth, detail: error.code);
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
  Future<Circle> createCircle({
    required String name,
    required String displayName,
    bool isPublic = false,
  }) async =>
      _offline();

  @override
  Future<Circle> joinByCode({required String code, required String displayName}) async => _offline();

  @override
  Future<Circle> joinPublic({required String circleId, required String displayName}) async =>
      _offline();

  @override
  Stream<CircleSnapshot> watchCircle(String circleId) => const Stream<CircleSnapshot>.empty();

  @override
  Stream<List<CircleSummary>> watchMyCircles() =>
      Stream<List<CircleSummary>>.value(const <CircleSummary>[]);

  @override
  Stream<List<CircleSummary>> watchOpenCircles() =>
      Stream<List<CircleSummary>>.value(const <CircleSummary>[]);

  @override
  Future<void> claimJuz({
    required String circleId,
    required int number,
    required String displayName,
  }) async =>
      _offline();

  @override
  Future<void> releaseJuz({required String circleId, required JuzSlot slot}) async => _offline();

  @override
  Future<void> markJuzDone({required String circleId, required JuzSlot slot}) async => _offline();

  @override
  Future<String?> inviteCode(String circleId) async => null;

  @override
  Future<void> setVisibility({required String circleId, required bool isPublic}) async => _offline();

  @override
  Future<void> leaveCircle(String circleId) async => _offline();

  @override
  Future<void> deleteCircle(String circleId) async => _offline();

  @override
  Future<void> removeMember({required String circleId, required String memberUid}) async =>
      _offline();
}
