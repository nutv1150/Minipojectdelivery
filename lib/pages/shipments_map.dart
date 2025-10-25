import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class ShipmentsMapPage extends StatefulWidget {
  const ShipmentsMapPage({super.key});

  @override
  State<ShipmentsMapPage> createState() => _ShipmentsMapPageState();
}

class _ShipmentsMapPageState extends State<ShipmentsMapPage> {
  final _db = FirebaseFirestore.instance;
  final mapController = MapController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ตำแหน่งไรเดอร์ (เรียลไทม์)')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _db
            .collection('shipments')
            .where('status', whereIn: [2, 3])
            .snapshots(includeMetadataChanges: true),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('เกิดข้อผิดพลาด: ${snap.error}'));
          }

          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(child: Text('ยังไม่มีไรเดอร์ที่กำลังจัดส่ง'));
          }

          final markers = <Marker>[];

          for (final d in docs) {
            final data = d.data() as Map<String, dynamic>;
            final receiverName = data['receiverName'] ?? '-';
            final address = data['receiverAddress'] ?? '-';

            // ✅ จุดไรเดอร์
            // ✅ จุดไรเดอร์
            if (data['currentRiderLocation'] != null) {
              final loc = data['currentRiderLocation'];

              double? lat;
              double? lon;

              // GeoPoint
              if (loc is GeoPoint) {
                lat = loc.latitude;
                lon = loc.longitude;
              }
              // Map เช่น {latitude: 16.24, longitude: 103.24}
              else if (loc is Map &&
                  loc['latitude'] != null &&
                  loc['longitude'] != null) {
                lat = (loc['latitude'] as num).toDouble();
                lon = (loc['longitude'] as num).toDouble();
              }
              // Array เช่น [16.24, 103.24]
              else if (loc is List && loc.length == 2) {
                lat = (loc[0] as num).toDouble();
                lon = (loc[1] as num).toDouble();
              }

              // แสดง marker ถ้าพบพิกัด
              if (lat != null && lon != null) {
                final pos = LatLng(lat, lon);
                markers.add(
                  Marker(
                    point: pos,
                    width: 60,
                    height: 60,
                    child: Tooltip(
                      message: '🛵 $receiverName\n($address)',
                      child: const Icon(
                        Icons.delivery_dining,
                        color: Colors.blueAccent,
                        size: 42,
                      ),
                    ),
                  ),
                );

                // ✅ ขยับกล้องตามไรเดอร์แบบเรียลไทม์
                Future.delayed(const Duration(milliseconds: 400), () {
                  if (mounted) mapController.move(pos, 15);
                });
              }
            }

            // ✅ จุดต้นทาง (ผู้ส่ง)
            if (data['senderLocation'] != null) {
              final gp = data['senderLocation'] as GeoPoint;
              markers.add(
                Marker(
                  point: LatLng(gp.latitude, gp.longitude),
                  width: 40,
                  height: 40,
                  child: const Icon(Icons.store, color: Colors.green, size: 30),
                ),
              );
            }

            // ✅ จุดปลายทาง (ผู้รับ)
            if (data['receiverLocation'] != null) {
              final gp = data['receiverLocation'] as GeoPoint;
              markers.add(
                Marker(
                  point: LatLng(gp.latitude, gp.longitude),
                  width: 40,
                  height: 40,
                  child: const Icon(
                    Icons.location_pin,
                    color: Colors.red,
                    size: 34,
                  ),
                ),
              );
            }
          }

          // ✅ ตั้งค่าเริ่มต้น
          LatLng center = const LatLng(16.245, 103.25);
          if (markers.isNotEmpty) center = markers.first.point;

          return FlutterMap(
            mapController: mapController,
            options: MapOptions(initialCenter: center, initialZoom: 13),
            children: [
              // ✅ ใช้ TileLayer ของ MapTiler หรือ OpenStreetMap ก็ได้
              TileLayer(
                urlTemplate:
                    'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                subdomains: const ['a', 'b', 'c'],
                userAgentPackageName: 'com.flutter_features',
              ),

              // ✅ แสดง marker ทั้งหมด
              MarkerLayer(markers: markers),
            ],
          );
        },
      ),
    );
  }
}
