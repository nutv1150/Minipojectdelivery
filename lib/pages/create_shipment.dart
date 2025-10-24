// lib/pages/create_shipment.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:latlong2/latlong.dart';

/// สถานะการจัดส่ง
/// [1] รอไรเดอร์รับสินค้า
/// [2] ไรเดอร์รับงาน (กำลังเดินทางมารับสินค้า)
/// [3] ไรเดอร์รับสินค้าแล้วและกำลังจัดส่ง
/// [4] จัดส่งสำเร็จ
class ShipmentStatus {
  static const int waitingRider = 1;
  static const int riderAccepted = 2;
  static const int onDelivery = 3;
  static const int delivered = 4;
}

class CreateShipmentPage extends StatefulWidget {
  const CreateShipmentPage({super.key});
  @override
  State<CreateShipmentPage> createState() => _CreateShipmentPageState();
}

class _CreateShipmentPageState extends State<CreateShipmentPage> {
  final _form = GlobalKey<FormState>();

  // ฟิลด์สำหรับผู้รับ
  final _receiverName = TextEditingController();
  final _receiverPhone = TextEditingController();
  final _note = TextEditingController(); // โน้ต/รายละเอียดเพิ่มเติม

  // ที่อยู่ (กำหนดได้ 2 จุด: ต้นทาง/ปลายทาง)
  final _senderAddress = TextEditingController();
  final _receiverAddress = TextEditingController();

  GeoPoint? _senderGeo;
  GeoPoint? _receiverGeo;

  // รูปสินค้า
  File? _productImage;

  bool _loading = false;

  // ==========================
  // Utilities
  // ==========================
  void _toast(String m, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), backgroundColor: error ? Colors.red : null),
    );
  }

  Future<void> _pickProductImage() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (x != null) setState(() => _productImage = File(x.path));
  }

  /// เลือกพิกัดจากหน้าแผนที่ (ต้องมี route '/map_picker' ส่งกลับ LatLng)
  Future<void> _pickLocation({required bool forSender}) async {
    final p = await Navigator.pushNamed(context, '/map_picker');
    if (p is LatLng) {
      setState(() {
        final g = GeoPoint(p.latitude, p.longitude);
        if (forSender) {
          _senderGeo = g;
        } else {
          _receiverGeo = g;
        }
      });
      _toast('เลือกพิกัดเรียบร้อย');
    } else {
      _toast('ยังไม่ได้เลือกพิกัด', error: true);
    }
  }

  /// อัปโหลดไฟล์ขึ้น Supabase แล้วคืน public URL
  Future<String?> _uploadToSupabase(File file) async {
    try {
      final supabase = Supabase.instance.client;

      // แนะนำให้ใช้ bucket ชื่อ 'user-uploads' หรือ 'shipments'
      // ตั้งเป็น Public (หรือใช้ signed URL ก็ได้)
      const bucket = 'user-uploads';

      final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
      final path =
          'shipments/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';

      await supabase.storage
          .from(bucket)
          .upload(
            path,
            file,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );

      // สร้าง public URL
      final publicUrl = supabase.storage.from(bucket).getPublicUrl(path);
      return publicUrl;
    } catch (e) {
      _toast('อัปโหลดรูปไม่สำเร็จ: $e', error: true);
      return null;
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_senderGeo == null || _receiverGeo == null) {
      _toast('กรุณาเลือกพิกัด ต้นทาง/ปลายทาง ให้ครบ', error: true);
      return;
    }

    setState(() => _loading = true);

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        _toast('ยังไม่ได้เข้าสู่ระบบ', error: true);
        return;
      }

      // 1) อัปโหลดรูปสินค้าไป Supabase (ถ้ามี)
      String productImageUrl = '';
      if (_productImage != null) {
        final url = await _uploadToSupabase(_productImage!);
        if (url != null) productImageUrl = url;
      }

      // 2) บันทึกเอกสารไป Firestore
      final ref = FirebaseFirestore.instance.collection('shipments').doc();

      await ref.set({
        'id': ref.id,
        'senderId': uid,

        // ผู้รับ
        'receiverName': _receiverName.text.trim(),
        'receiverPhone': _receiverPhone.text.trim(),

        // ที่อยู่/พิกัด
        'senderAddress': _senderAddress.text.trim(),
        'receiverAddress': _receiverAddress.text.trim(),
        'senderLocation': _senderGeo, // GeoPoint
        'receiverLocation': _receiverGeo, // GeoPoint
        // รูปสินค้า
        'productImage': productImageUrl,

        // สถานะเริ่มต้น
        'status': ShipmentStatus.waitingRider, // 1
        // จะเติมทีหลังโดยฝั่งไรเดอร์
        'riderId': '',
        'currentRiderLocation': null,

        // โน้ตเพิ่มเติม
        'note': _note.text.trim(),

        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      _toast('สร้างรายการส่งสินค้าเรียบร้อย');
      Navigator.pop(context, true);
    } catch (e) {
      _toast('บันทึกไม่สำเร็จ: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _receiverName.dispose();
    _receiverPhone.dispose();
    _senderAddress.dispose();
    _receiverAddress.dispose();
    _note.dispose();
    super.dispose();
  }

  // ==========================
  // UI
  // ==========================
  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFFFFF2ED);
    const red = Color(0xFFE74C3C);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: const Text('สร้างรายการส่งสินค้า'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // รูปสินค้า
                Center(
                  child: InkWell(
                    onTap: _pickProductImage,
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 48,
                          backgroundColor: Colors.black12,
                          backgroundImage: _productImage != null
                              ? FileImage(_productImage!)
                              : null,
                          child: _productImage == null
                              ? const Icon(
                                  Icons.camera_alt,
                                  color: Colors.black45,
                                )
                              : null,
                        ),
                        const SizedBox(height: 6),
                        const Text('เลือกรูปสินค้า'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  'ข้อมูลผู้รับ',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),

                TextFormField(
                  controller: _receiverName,
                  decoration: const InputDecoration(
                    labelText: 'ชื่อผู้รับ',
                    prefixIcon: Icon(Icons.person),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกชื่อผู้รับ' : null,
                ),
                const SizedBox(height: 10),

                TextFormField(
                  controller: _receiverPhone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'เบอร์โทรผู้รับ',
                    prefixIcon: Icon(Icons.phone),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกเบอร์โทรผู้รับ' : null,
                ),
                const SizedBox(height: 16),

                const Text(
                  'ต้นทาง',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),

                TextFormField(
                  controller: _senderAddress,
                  decoration: InputDecoration(
                    labelText: 'ที่อยู่ต้นทาง',
                    prefixIcon: const Icon(Icons.location_on),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.map),
                      onPressed: () => _pickLocation(forSender: true),
                      tooltip: 'เลือกจากแผนที่',
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.gps_fixed,
                      size: 18,
                      color: Colors.black54,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _senderGeo == null
                            ? 'ยังไม่เลือกพิกัดต้นทาง'
                            : 'พิกัด: ${_senderGeo!.latitude.toStringAsFixed(6)}, ${_senderGeo!.longitude.toStringAsFixed(6)}',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                const Text(
                  'ปลายทาง',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),

                TextFormField(
                  controller: _receiverAddress,
                  decoration: InputDecoration(
                    labelText: 'ที่อยู่ปลายทาง',
                    prefixIcon: const Icon(Icons.location_on_outlined),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.map),
                      onPressed: () => _pickLocation(forSender: false),
                      tooltip: 'เลือกจากแผนที่',
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.gps_fixed,
                      size: 18,
                      color: Colors.black54,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _receiverGeo == null
                            ? 'ยังไม่เลือกพิกัดปลายทาง'
                            : 'พิกัด: ${_receiverGeo!.latitude.toStringAsFixed(6)}, ${_receiverGeo!.longitude.toStringAsFixed(6)}',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _note,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'รายละเอียดเพิ่มเติม (ถ้ามี)',
                    prefixIcon: Icon(Icons.notes),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: red,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('สร้างรายการส่งสินค้า'),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
