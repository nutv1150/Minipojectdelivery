import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class ReceiverShipmentsMapPage extends StatelessWidget {
  final String? receiverId;
  const ReceiverShipmentsMapPage({super.key, this.receiverId});

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('ติดตามพัสดุ (เรียลไทม์)')),
      body: StreamBuilder<QuerySnapshot>(
        stream: db
            .collection('shipments')
            .where('receiverId', isEqualTo: receiverId ?? '')
            .where('status', whereIn: [2, 3])
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          if (docs.isEmpty)
            return const Center(child: Text('ไม่มีพัสดุกำลังจัดส่ง'));

          final markers = <Marker>[];
          LatLng? center;

          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            final receiverLoc = data['receiverLocation'] as GeoPoint?;
            final riderLoc = data['currentRiderLocation'] as GeoPoint?;
            final senderLoc = data['senderLocation'] as GeoPoint?;

            if (senderLoc != null) {
              final pos = LatLng(senderLoc.latitude, senderLoc.longitude);
              markers.add(
                Marker(
                  point: pos,
                  child: const Icon(Icons.store, color: Colors.red, size: 35),
                ),
              );
              center ??= pos;
            }
            if (receiverLoc != null) {
              final pos = LatLng(receiverLoc.latitude, receiverLoc.longitude);
              markers.add(
                Marker(
                  point: pos,
                  child: const Icon(Icons.home, color: Colors.green, size: 35),
                ),
              );
            }
            if (riderLoc != null) {
              final pos = LatLng(riderLoc.latitude, riderLoc.longitude);
              markers.add(
                Marker(
                  point: pos,
                  child: const Icon(
                    Icons.delivery_dining,
                    color: Colors.blueAccent,
                    size: 40,
                  ),
                ),
              );
              center ??= pos;
            }
          }

          return FlutterMap(
            options: MapOptions(
              initialCenter: center ?? const LatLng(16.24, 103.25),
              initialZoom: 13.5,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.flutter_features',
              ),
              MarkerLayer(markers: markers),
            ],
          );
        },
      ),
    );
  }
}
