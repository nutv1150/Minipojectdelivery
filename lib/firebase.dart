// lib/firebase.dart
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

class FirebaseBootstrap {
  static bool _done = false;

  static Future<void> ensureInitialized() async {
    if (_done) return; // กันเรียกซ้ำรอบหลัง
    if (Firebase.apps.isEmpty) {
      // มีแอปยัง? ถ้ายังค่อย init
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    _done = true;
  }
}
