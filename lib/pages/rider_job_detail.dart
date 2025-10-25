import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RiderJobDetailPage extends StatefulWidget {
  const RiderJobDetailPage({super.key});

  @override
  State<RiderJobDetailPage> createState() => _RiderJobDetailPageState();
}

class _RiderJobDetailPageState extends State<RiderJobDetailPage> {
  late final String shipmentId =
      ModalRoute.of(context)!.settings.arguments as String;

  final _picker = ImagePicker();
  final _db = FirebaseFirestore.instance;
  final supabase = Supabase.instance.client;

  StreamSubscription<Position>? _posSub;
  bool _sharing = false;
  bool _uploading = false;

  String _statusText(int s) => switch (s) {
    1 => 'รอรับ',
    2 => 'กำลังไปรับสินค้า',
    3 => 'กำลังจัดส่ง',
    4 => 'จัดส่งสำเร็จ',
    _ => 'ไม่ทราบ',
  };

  @override
  void dispose() {
    print('🧹 dispose() - หยุดแชร์ตำแหน่ง');
    _posSub?.cancel();
    _posSub = null;
    super.dispose();
  }

  // 📸 ถ่ายรูปจากกล้อง
  Future<File?> _pickImage() async {
    final x = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
    );
    return x != null ? File(x.path) : null;
  }

  // ☁️ อัปโหลดรูปขึ้น Supabase แล้วคืน URL
  Future<String?> _uploadPhoto(File img, String field) async {
    try {
      setState(() => _uploading = true);
      final filename =
          '$shipmentId-$field-${DateTime.now().millisecondsSinceEpoch}.jpg';
      final path = 'rider_photos/$filename';

      await supabase.storage.from('user-uploads').upload(path, img);
      final url = supabase.storage.from('user-uploads').getPublicUrl(path);
      return url;
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('อัปโหลดรูปไม่สำเร็จ: $e')));
      return null;
    } finally {
      setState(() => _uploading = false);
    }
  }

  // 🧭 เริ่มแชร์ตำแหน่ง
  Future<void> _startShare() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw 'Location service ปิดอยู่';

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) throw 'ไม่ได้รับอนุญาตตำแหน่ง';
      }
      if (perm == LocationPermission.deniedForever) throw 'ถูกปฏิเสธถาวร';

      _posSub
          ?.cancel(); // 👈 ปิด stream เก่าก่อนเริ่มใหม่ (กัน error engine ซ้อน)
      _posSub =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              distanceFilter: 5, // แชร์ทุก 5 เมตร
            ),
          ).listen((pos) {
            print('📍 ตำแหน่งใหม่: ${pos.latitude}, ${pos.longitude}');
            FirebaseFirestore.instance
                .collection('shipments')
                .doc(shipmentId)
                .update({
                  'currentRiderLocation': GeoPoint(pos.latitude, pos.longitude),
                  'updatedAt': FieldValue.serverTimestamp(),
                });
          });

      setState(() => _sharing = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('เริ่มแชร์ตำแหน่งเรียลไทม์แล้ว ✅')),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('เริ่มแชร์ไม่สำเร็จ: $e')));
    }
  }

  void _stopShare() {
    print('🛑 หยุดแชร์ตำแหน่ง');
    _posSub?.cancel();
    _posSub = null;
    setState(() => _sharing = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('หยุดแชร์ตำแหน่งแล้ว 🛑')));
  }

  // 🟢 อัปเดตสถานะ + แนบรูป
  Future<void> _updateStatus(int to) async {
    final ref = _db.collection('shipments').doc(shipmentId);
    final field = 'photoStatus$to';

    try {
      final img = await _pickImage();
      String? url;
      if (img != null) url = await _uploadPhoto(img, field);

      await ref.update({
        'status': to,
        if (url != null) field: url,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('อัปเดตสถานะ: ${_statusText(to)} สำเร็จ')),
      );

      // ✅ เมื่อเข้าสถานะ 3: เปิดหน้า map ทันที (ไม่แทนหน้าเก่า)
      if (to == 3) {
        await _startShare(); // เริ่มแชร์เรียลไทม์
        if (!mounted) return;
        Navigator.pushNamed(
          context,
          '/rider_delivery_map',
          arguments: shipmentId,
        );
      }

      // ✅ หยุดแชร์เมื่อเสร็จงาน
      if (to == 4) _stopShare();
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('อัปเดตไม่สำเร็จ: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = _db.collection('shipments').doc(shipmentId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('รายละเอียดงานไรเดอร์'),
        actions: [
          IconButton(
            tooltip: 'ดูหน้าติดตาม',
            onPressed: () => Navigator.pushNamed(
              context,
              '/track_shipment',
              arguments: shipmentId,
            ),
            icon: const Icon(Icons.map),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('ผิดพลาด: ${snap.error}'));
          }
          if (!snap.hasData || !snap.data!.exists) {
            return const Center(child: CircularProgressIndicator());
          }

          final d = snap.data!.data()!;
          final status = (d['status'] ?? 0) as int;
          final receiverName = (d['receiverName'] ?? '') as String;
          final receiverPhone = (d['receiverPhone'] ?? '') as String;
          final senderAddress = (d['senderAddress'] ?? '') as String;
          final receiverAddress = (d['receiverAddress'] ?? '') as String;
          final productImage = (d['productImage'] ?? '') as String;

          bool hasPhoto(int s) =>
              d['photoStatus$s'] != null &&
              (d['photoStatus$s'] as String).isNotEmpty;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: productImage.isEmpty
                        ? Container(
                            width: 80,
                            height: 80,
                            color: Colors.black12,
                            child: const Icon(Icons.inventory_2_outlined),
                          )
                        : Image.network(
                            productImage,
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _L('สถานะ', _statusText(status)),
                        _L('ผู้รับ', receiverName),
                        _L('โทร', receiverPhone),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _L('จาก (ผู้ส่ง)', senderAddress),
              _L('ถึง (ผู้รับ)', receiverAddress),
              const SizedBox(height: 16),

              if (_uploading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(8.0),
                    child: CircularProgressIndicator(),
                  ),
                ),

              const Divider(height: 24),
              // ✅ ปุ่มเปิดแผนที่
              if (status >= 3 && status < 4)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.map),
                    label: const Text('เปิดแผนที่ (เรียลไทม์)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () {
                      Navigator.pushNamed(
                        context,
                        '/rider_delivery_map',
                        arguments: shipmentId,
                      );
                    },
                  ),
                ),

              // ✅ ปุ่มเฉพาะสถานะที่ยังไม่มีรูป
              if (status < 4) ...[
                if (!hasPhoto(2))
                  _ActionButton(
                    label: 'สถานะ 2: กำลังไปรับสินค้า',
                    color: Colors.blue,
                    onTap: () => _updateStatus(2),
                  ),
                if (hasPhoto(2) && !hasPhoto(3))
                  _ActionButton(
                    label: 'สถานะ 3: รับสินค้าแล้ว / กำลังจัดส่ง',
                    color: Colors.teal,
                    onTap: () => _updateStatus(3),
                  ),
                if (hasPhoto(3) && !hasPhoto(4))
                  _ActionButton(
                    label: 'สถานะ 4: จัดส่งสำเร็จ',
                    color: Colors.green,
                    onTap: () => _updateStatus(4),
                  ),
              ] else
                const Center(
                  child: Chip(
                    label: Text('งานนี้เสร็จแล้ว'),
                    backgroundColor: Color(0xFFE8F5E9),
                  ),
                ),

              const SizedBox(height: 24),

              // ✅ แสดงรูปสถานะที่มีอยู่เท่านั้น
              for (int i in [2, 3, 4])
                if (hasPhoto(i))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'รูปสถานะ ${_statusText(i)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            d['photoStatus$i'],
                            height: 160,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

// 🔹 ตัวช่วยแสดง label-value
class _L extends StatelessWidget {
  final String k;
  final String v;
  const _L(this.k, this.v);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text('$k :', style: const TextStyle(color: Colors.black54)),
          ),
          Expanded(child: Text(v.isEmpty ? '-' : v)),
        ],
      ),
    );
  }
}

// 🔹 ปุ่มกดสถานะ
class _ActionButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ActionButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
        ),
        onPressed: onTap,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}
