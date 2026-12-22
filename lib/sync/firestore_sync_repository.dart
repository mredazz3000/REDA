/// تنفيذ المزامنة على Cloud Firestore: مستند لكل نوع بيانات تحت
/// users/{uid}/sync، والقواعد على السيرفر بتمنع أي حد تاني يقرأ أو يكتب.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import 'sync_repository.dart';

class FirestoreSyncRepository implements SyncRepository {
  FirestoreSyncRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid, String docId) => _db
      .collection('users')
      .doc(uid)
      .collection('sync')
      .doc(docId);

  @override
  Future<Map<String, dynamic>?> pull({required String uid, required String docId}) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> snapshot = await _doc(uid, docId).get();
      if (!snapshot.exists) return null;
      return snapshot.data();
    } on FirebaseException catch (error) {
      throw SyncUnavailable(error.code);
    }
  }

  @override
  Future<void> push({
    required String uid,
    required String docId,
    required Map<String, dynamic> data,
  }) async {
    try {
      await _doc(uid, docId).set(<String, dynamic>{
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      throw SyncUnavailable(error.code);
    }
  }
}
