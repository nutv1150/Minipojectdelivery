// lib/pages/rider_preview_job.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class RiderPreviewJobPage extends StatelessWidget {
  final String shipmentId;
  const RiderPreviewJobPage({super.key, required this.shipmentId});

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('รายละเอียดก่อนรับงาน')),
      body: FutureBuilder<DocumentSnapshot>(
        future: db.collection('shipments').doc(shipmentId).get(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snap.data!.exists) {
            return const Center(child: Text('ไม่พบข้อมูล Shipment'));
          }

          final data = snap.data!.data() as Map<String, dynamic>;
          final sender = data['senderAddress'] ?? '-';
          final receiver = data['receiverName'] ?? '-';
          final receiverPhone = data['receiverPhone'] ?? '-';
          final toAddr = data['receiverAddress'] ?? '-';
          final senderLoc = data['senderLocation'];
          final receiverLoc = data['receiverLocation'];
          final img = data['productImage'] ?? '';

          LatLng? sPos;
          LatLng? rPos;
          if (senderLoc != null && senderLoc is GeoPoint) {
            sPos = LatLng(senderLoc.latitude, senderLoc.longitude);
          }
          if (receiverLoc != null && receiverLoc is GeoPoint) {
            rPos = LatLng(receiverLoc.latitude, receiverLoc.longitude);
          }

          final markers = <Marker>[];
          if (sPos != null) {
            markers.add(
              Marker(
                point: sPos,
                width: 60,
                height: 60,
                child: const Icon(Icons.store, color: Colors.red, size: 38),
              ),
            );
          }
          if (rPos != null) {
            markers.add(
              Marker(
                point: rPos,
                width: 60,
                height: 60,
                child: const Icon(Icons.home, color: Colors.green, size: 38),
              ),
            );
          }

          return Column(
            children: [
              // แผนที่
              Expanded(
                flex: 2,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: sPos ?? rPos ?? const LatLng(16.245, 103.25),
                    initialZoom: 13,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=bIEb89hLc1C1ElJOC4u7',
                      userAgentPackageName: 'com.flutter_features',
                    ),

                    if (markers.isNotEmpty) MarkerLayer(markers: markers),
                    if (sPos != null && rPos != null)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: [sPos, rPos],
                            color: Colors.blueAccent,
                            strokeWidth: 3.5,
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              // ข้อมูล Shipment
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (img.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            img,
                            width: double.infinity,
                            height: 150,
                            fit: BoxFit.cover,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Text('ผู้ส่ง: $sender'),
                      Text('ผู้รับ: $receiver'),
                      Text('โทร: $receiverPhone'),
                      Text('ที่อยู่: $toAddr'),
                      const Spacer(),

                      // 🔹 ปุ่มยืนยันรับงาน
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.check),
                          label: const Text('ยืนยันรับงานนี้'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: () async {
                            if (uid == null) return;
                            try {
                              // ✅ ตรวจสอบว่ามีงานค้างอยู่หรือไม่ (status 2, 3)
                              final existing = await db
                                  .collection('shipments')
                                  .where('riderId', isEqualTo: uid)
                                  .where('status', whereIn: [2, 3])
                                  .limit(1)
                                  .get();

                              if (existing.docs.isNotEmpty) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'คุณมีงานที่ยังไม่เสร็จ กรุณาส่งของให้เสร็จก่อนรับงานใหม่',
                                    ),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                                return;
                              }

                              // ✅ ถ้าไม่มีงานค้าง ให้รับงานนี้ได้
                              await db
                                  .collection('shipments')
                                  .doc(shipmentId)
                                  .update({
                                    'riderId': uid,
                                    'status': 2, // กำลังไปรับสินค้า
                                    'updatedAt': FieldValue.serverTimestamp(),
                                    'acceptedAt': FieldValue.serverTimestamp(),
                                  });

                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('รับงานสำเร็จ!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                              Navigator.pop(context, true);
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('เกิดข้อผิดพลาด: $e'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
