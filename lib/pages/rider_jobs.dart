import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

class RiderJobsPage extends StatefulWidget {
  const RiderJobsPage({super.key});
  @override
  State<RiderJobsPage> createState() => _RiderJobsPageState();
}

class _RiderJobsPageState extends State<RiderJobsPage> {
  final _db = FirebaseFirestore.instance;
  StreamSubscription<Position>? _gpsStream;

  Future<void> _acceptJob(String shipmentId) async {
    try {
      // ✅ อัปเดตสถานะเป็น "รอรับสินค้า"
      await _db.collection('shipments').doc(shipmentId).update({'status': 2});

      // ✅ ขออนุญาตและเริ่มแชร์พิกัด
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw 'Location service ปิดอยู่';

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever ||
          perm == LocationPermission.denied) {
        throw 'ไม่มีสิทธิ์เข้าถึงตำแหน่ง';
      }

      // ✅ เริ่มส่งพิกัด real-time
      _gpsStream =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen((pos) async {
            await _db.collection('shipments').doc(shipmentId).update({
              'currentRiderLocation': GeoPoint(pos.latitude, pos.longitude),
              'updatedAt': FieldValue.serverTimestamp(),
            });
          });

      // ✅ เปลี่ยนสถานะเป็น “กำลังจัดส่ง” และเปิดแผนที่ติดตาม
      await _db.collection('shipments').doc(shipmentId).update({'status': 3});

      if (mounted) {
        Navigator.pushNamed(
          context,
          '/rider_delivery_map',
          arguments: shipmentId,
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('เกิดข้อผิดพลาด: $e')));
    }
  }

  @override
  void dispose() {
    _gpsStream?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 🔹 ตัวอย่าง UI แสดงรายการงาน
    return Scaffold(
      appBar: AppBar(title: const Text('งานรอรับ')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _db
            .collection('shipments')
            .where('status', isEqualTo: 1) // งานที่ยังไม่ถูกกดรับ
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('ยังไม่มีงานรอรับ'));
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final data = docs[i].data() as Map<String, dynamic>;
              final id = docs[i].id;
              return ListTile(
                title: Text(data['receiverName'] ?? 'ไม่ทราบชื่อผู้รับ'),
                subtitle: Text('ปลายทาง: ${data['receiverAddress'] ?? '-'}'),
                trailing: ElevatedButton(
                  onPressed: () {
                    Navigator.pushNamed(
                      context,
                      '/rider_preview_job',
                      arguments: id,
                    );
                  },
                  child: const Text('รับงาน'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
