import 'dart:developer';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../utils/shipment_status.dart';

class TrackShipmentPage extends StatelessWidget {
  final _mapTilerKey = 'bIEb89hLc1C1ElJOC4u7';
  const TrackShipmentPage({super.key});

  @override
  Widget build(BuildContext context) {
    final shipmentId = ModalRoute.of(context)!.settings.arguments as String;
    final docRef = FirebaseFirestore.instance
        .collection('shipments')
        .doc(shipmentId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ติดตามสถานะจัดส่ง'),
        actions: [
          IconButton(
            tooltip: 'คัดลอก ID',
            onPressed: () {
              log('shipmentId: $shipmentId');
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Shipment ID: $shipmentId')),
              );
            },
            icon: const Icon(Icons.check),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: docRef.snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snap.hasData || !snap.data!.exists) {
            return const Center(child: Text('ไม่พบข้อมูล Shipment'));
          }

          final data = snap.data!.data() as Map<String, dynamic>;
          final status = (data['status'] ?? 0) as int;

          final GeoPoint? to = data['receiverLocation'];
          final GeoPoint? from = data['senderLocation'];
          // ถ้ามีพิกัดไรเดอร์ปัจจุบันก็ใช้ได้ เช่น data['riderLocation']

          final markers = <Marker>[];
          LatLng? center;

          if (to != null) {
            final m = LatLng(to.latitude, to.longitude);
            center ??= m;
            markers.add(
              Marker(
                point: m,
                width: 40,
                height: 40,
                child: const Icon(
                  Icons.location_on,
                  color: Colors.red,
                  size: 40,
                ),
              ),
            );
          }
          if (from != null) {
            final m = LatLng(from.latitude, from.longitude);
            center ??= m;
            markers.add(
              Marker(
                point: m,
                width: 36,
                height: 36,
                child: const Icon(
                  Icons.store_mall_directory,
                  color: Colors.green,
                  size: 36,
                ),
              ),
            );
          }

          center ??= const LatLng(13.7563, 100.5018);

          return Column(
            children: [
              // แผนที่
              Expanded(
                child: FlutterMap(
                  options: MapOptions(initialCenter: center!, initialZoom: 15),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=$_mapTilerKey',
                      userAgentPackageName: 'com.flutter_features',
                    ),
                    if (markers.isNotEmpty) MarkerLayer(markers: markers),
                  ],
                ),
              ),

              // แผงสถานะด้านล่าง
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  boxShadow: [
                    BoxShadow(
                      blurRadius: 10,
                      color: Colors.black.withOpacity(.05),
                    ),
                  ],
                ),
                child: _StatusPanel(data: data, status: status),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  final Map<String, dynamic> data;
  final int status;
  const _StatusPanel({required this.data, required this.status});

  @override
  Widget build(BuildContext context) {
    final rcvName = (data['receiverName'] ?? '-') as String;
    final rcvPhone = (data['receiverPhone'] ?? '-') as String;
    final fromName =
        (data['senderName'] ?? '') as String?; // เผื่อมีเก็บชื่อผู้ส่ง
    final fromAddr = (data['senderAddress'] ?? '-') as String;
    final toAddr = (data['receiverAddress'] ?? '-') as String;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              ShipmentStatus.icon(status),
              color: ShipmentStatus.color(status),
            ),
            const SizedBox(width: 8),
            Text(
              'สถานะ: ${ShipmentStatus.text(status)}',
              style: TextStyle(
                color: ShipmentStatus.color(status),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CircleAvatar(radius: 22, child: Icon(Icons.person)),
            const SizedBox(width: 12),
            Expanded(
              child: DefaultTextStyle(
                style: TextStyle(color: Colors.grey.shade800),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ผู้รับ: $rcvName',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    InkWell(
                      onTap: () {}, // จะใส่โทรออกก็ได้
                      child: Text(
                        'โทร: $rcvPhone',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('จาก: ${fromName ?? ''}'),
                    Text(
                      fromAddr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'ถึงง: $toAddr',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
