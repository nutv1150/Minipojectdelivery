import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupaService {
  static final _client = Supabase.instance.client;

  /// อัปโหลดไฟล์ขึ้น Supabase Storage และคืน public URL
  static Future<String?> uploadImage({
    required String bucket, // เช่น 'user-uploads'
    required String path, // เช่น 'users/<uid>/profile.jpg'
    required File file,
    String contentType = 'image/jpeg',
  }) async {
    if (!await file.exists()) return null;

    await _client.storage
        .from(bucket)
        .uploadBinary(
          path,
          await file.readAsBytes(),
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );

    // public bucket → ใช้ URL ถาวร
    return _client.storage.from(bucket).getPublicUrl(path);
  }

  /// ถ้า bucket เป็น private และอยากสร้างลิงก์ชั่วคราว
  static Future<String?> createSignedUrl({
    required String bucket,
    required String path,
    int expiresInSec = 3600, // 1 ชม.
  }) async {
    final signed = await _client.storage
        .from(bucket)
        .createSignedUrl(path, expiresInSec);
    return signed;
  }
}
