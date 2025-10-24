import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'supabase_service.dart';

class AuthService {
  static final _auth = FirebaseAuth.instance;
  static final _db = FirebaseFirestore.instance;

  // --- register / signIn คงเดิม ---
  static Future<User> registerEmail({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );
    return cred.user!;
  }

  static Future<User> signInEmail({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );
    return cred.user!;
  }

  // --- อัปโหลดไป Supabase แล้วคืน URL ---
  static Future<String?> _uploadToSupabase({
    required String uid,
    required String localPath,
    required String fileName, // 'profile.jpg' หรือ 'vehicle.jpg'
    String bucket = 'user-uploads', // << ตั้งให้ตรงกับของคุณ
    bool useSignedUrl = false, // true ถ้า bucket เป็น private
  }) async {
    if (localPath.isEmpty) return null;
    final file = File(localPath);
    if (!await file.exists()) {
      debugPrint('[SupaUpload] file not found: $localPath');
      return null;
    }

    final path = 'users/$uid/$fileName';

    final publicUrl = await SupaService.uploadImage(
      bucket: bucket,
      path: path,
      file: file,
      contentType: 'image/jpeg',
    );
    if (publicUrl == null) return null;

    if (useSignedUrl) {
      // ถ้า bucket เป็น private
      final signed = await SupaService.createSignedUrl(
        bucket: bucket,
        path: path,
        expiresInSec: 3600,
      );
      return signed;
    }

    return publicUrl; // public bucket
  }

  /// --- บันทึกโปรไฟล์ลง Firestore โดยรูปอยู่ Supabase ---
  static Future<void> saveProfile({
    required String uid,
    required String name,
    required String phone,
    required String address,
    required String role,
    String? profileImagePath,
    String? vehicleImagePath,
    String? licensePlate,
    GeoPoint? gpsGeoPoint,
  }) async {
    final profileUrl = (profileImagePath?.isNotEmpty ?? false)
        ? await _uploadToSupabase(
            uid: uid,
            localPath: profileImagePath!,
            fileName: 'profile.jpg',
          )
        : null;

    final vehicleUrl = (vehicleImagePath?.isNotEmpty ?? false)
        ? await _uploadToSupabase(
            uid: uid,
            localPath: vehicleImagePath!,
            fileName: 'vehicle.jpg',
          )
        : null;

    await _db.collection('users').doc(uid).set({
      'uid': uid,
      'name': name,
      'phone': phone,
      'address': address,
      'role': role,
      'photoUrl': profileUrl ?? '',
      'vehiclePhotoUrl': vehicleUrl ?? '',
      'licensePlate': licensePlate ?? '',
      'gpsLocation': gpsGeoPoint,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<String?> getRole(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    return doc.data()?['role'] ?? 'user';
  }

  static Future<void> signOut() async => _auth.signOut();
}
