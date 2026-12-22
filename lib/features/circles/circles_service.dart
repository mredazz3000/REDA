/// مكان واحد بيحدد أي تنفيذ للحلقات التطبيق بيستخدمه.
library;

import 'package:firebase_core/firebase_core.dart';

import 'circles_repository.dart';
import 'firestore_circles_repository.dart';

/// بترجع التنفيذ الحقيقي على Firebase لو التطبيق اتهيّأ، وغير كده نسخة
/// بترفض العمليات برسالة «مفيش اتصال» بدل ما تدّعي إنها نجحت.
CirclesRepository defaultCirclesRepository() {
  if (Firebase.apps.isEmpty) {
    return const UnavailableCirclesRepository();
  }
  return FirestoreCirclesRepository();
}
