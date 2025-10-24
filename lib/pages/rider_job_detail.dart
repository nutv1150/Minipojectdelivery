import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

class RiderJobDetailPage extends StatefulWidget {
  const RiderJobDetailPage({super.key});

  @override
  State<RiderJobDetailPage> createState() => _RiderJobDetailPageState();
}

class _RiderJobDetailPageState extends State<RiderJobDetailPage> {
  late final String shipmentId =
      ModalRoute.of(context)!.settings.arguments as String;

  StreamSubscription<Position>? _posSub;
  bool _sharing = false;

  String _statusText(int s) => switch (s) {
    1 => 'รอรับ',
    2 => 'กำลังไปรับ',
    3 => 'กำลังจัดส่ง',
    4 => 'สำเร็จ',
    _ => 'ไม่ทราบ',
  };

  @override
  void dispose() {
    _stopShare();
    super.dispose();
  }

  Future<void> _startShare() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw 'Location service ปิดอยู่';
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) {
          throw 'ไม่ได้รับอนุญาตตำแหน่ง';
        }
      }
      if (perm == LocationPermission.deniedForever) {
        throw 'ถูกปฏิเสธถาวร';
      }

      _posSub?.cancel();
      _posSub =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10, // อัปเดตทุก ~10 เมตร
            ),
          ).listen((pos) {
            FirebaseFirestore.instance
                .collection('shipments')
                .doc(shipmentId)
                .update({
                  'currentRiderLocation': GeoPoint(pos.latitude, pos.longitude),
                  'updatedAt': FieldValue.serverTimestamp(),
                });
          });

      setState(() => _sharing = true);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('เริ่มแชร์ตำแหน่งแล้ว')));
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('เริ่มแชร์ไม่สำเร็จ: $e')));
    }
  }

  void _stopShare() {
    _posSub?.cancel();
    _posSub = null;
    if (_sharing) {
      setState(() => _sharing = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('หยุดแชร์ตำแหน่งแล้ว')));
    }
  }

  Future<void> _updateStatus(int to) async {
    final ref = FirebaseFirestore.instance
        .collection('shipments')
        .doc(shipmentId);
    try {
      await ref.update({
        'status': to,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('อัปเดตสถานะ: ${_statusText(to)}')),
      );
      if (to == 4) _stopShare(); // เสร็จงานแล้วหยุดแชร์
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('อัปเดตไม่สำเร็จ: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseFirestore.instance
        .collection('shipments')
        .doc(shipmentId);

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

              // แชร์ตำแหน่ง
              SwitchListTile.adaptive(
                value: _sharing,
                onChanged: (v) => v ? _startShare() : _stopShare(),
                title: const Text('แชร์ตำแหน่งแบบเรียลไทม์'),
                subtitle: const Text('อัปเดตตำแหน่งให้ผู้ส่งเห็นบนแผนที่'),
              ),
              const SizedBox(height: 8),

              // ปุ่มอัปเดตสถานะ
              if (status < 4) ...[
                if (status <= 2)
                  _ActionButton(
                    label: status == 2
                        ? 'ไปรับสินค้าอยู่แล้ว'
                        : 'เริ่มไปรับสินค้า',
                    color: Colors.blue,
                    onTap: () => _updateStatus(2),
                  ),
                if (status <= 3)
                  _ActionButton(
                    label: 'รับสินค้าแล้ว',
                    color: Colors.teal,
                    onTap: () => _updateStatus(3),
                  ),
                _ActionButton(
                  label: 'ส่งสำเร็จ',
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
            ],
          );
        },
      ),
    );
  }
}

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
