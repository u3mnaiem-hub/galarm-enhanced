import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

class FirebaseHealthStatus {
  final bool isHealthy;
  final String? code;
  final String? messageAr;
  final String? messageEn;

  const FirebaseHealthStatus({
    required this.isHealthy,
    this.code,
    this.messageAr,
    this.messageEn,
  });

  static const ok = FirebaseHealthStatus(isHealthy: true);
}

class FirebaseHealthService {
  static Future<FirebaseHealthStatus> check() async {
    if (Firebase.apps.isEmpty) {
      return const FirebaseHealthStatus(
        isHealthy: false,
        code: 'not-initialized',
        messageAr:
            'Firebase غير مهيأ. تأكد من ملف google-services.json أو إعدادات المشروع.',
        messageEn:
            'Firebase is not initialized. Check google-services.json or project configuration.',
      );
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        // Not signed in yet — do not trigger a false permission-denied warning.
        return FirebaseHealthStatus.ok;
      }
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 6));
      return FirebaseHealthStatus.ok;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return const FirebaseHealthStatus(
          isHealthy: false,
          code: 'permission-denied',
          messageAr:
              'تنبيه Firebase: تم رفض الصلاحية (permission-denied). غالباً انتهت فترة التجربة (Test Mode 30 يوماً) في Firestore — قم بنشر ملف firestore.rules من لوحة Firebase Console.',
          messageEn:
              'Firebase Warning: Permission denied. Firestore Test Mode (30-day trial) likely expired — deploy firestore.rules in Firebase Console.',
        );
      }
      if (e.code.contains('api-key') || e.code == 'app-not-authorized') {
        return FirebaseHealthStatus(
          isHealthy: false,
          code: e.code,
          messageAr:
              'تنبيه Firebase: مفتاح API غير صالح أو معطّل (${e.code}). راجع مفاتيح Firebase Console.',
          messageEn:
              'Firebase Warning: API key is invalid or disabled (${e.code}). Check Firebase Console keys.',
        );
      }
      if (e.code == 'unauthenticated') {
        return const FirebaseHealthStatus(
          isHealthy: false,
          code: 'unauthenticated',
          messageAr:
              'تنبيه Firebase: انتهت جلسة تسجيل الدخول، يرجى إعادة تسجيل الدخول لمزامنة المنبهات المشتركة.',
          messageEn:
              'Firebase Warning: Session expired. Please sign in again to sync shared alarms.',
        );
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        // Offline / slow network is normal; don't alarm user as a broken key.
        return FirebaseHealthStatus.ok;
      }
      return FirebaseHealthStatus(
        isHealthy: false,
        code: e.code,
        messageAr: 'تنبيه Firebase (${e.code}): ${e.message ?? ''}',
        messageEn: 'Firebase Warning (${e.code}): ${e.message ?? ''}',
      );
    } catch (_) {
      return FirebaseHealthStatus.ok;
    }
  }
}
