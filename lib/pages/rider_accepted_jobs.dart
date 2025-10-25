// lib/pages/rider_accepted_jobs.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class RiderAcceptedJobsPage extends StatelessWidget {
  const RiderAcceptedJobsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final riderId = FirebaseAuth.instance.currentUser?.uid;
    if (riderId == null) {
      return const Scaffold(body: Center(child: Text('กรุณาเข้าสู่ระบบก่อน')));
    }

    // ดึงเฉพาะ shipment ที่ rider รับแล้ว (status 2 หรือ 3)
    final stream = FirebaseFirestore.instance
        .collection('shipments')
        .where('riderId', isEqualTo: riderId)
        .where('status', whereIn: [2, 3])
        .orderBy('createdAt', descending: true)
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('งานที่รับมาแล้ว')),
      body: StreamBuilder<QuerySnapshot>(
        stream: stream,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('เกิดข้อผิดพลาด: ${snap.error}'));
          }

          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(child: Text('ยังไม่มีงานที่รับมาแล้ว'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i].data() as Map<String, dynamic>;
              final id = docs[i].id;
              final sender = (d['senderAddress'] ?? '-') as String;
              final receiver = (d['receiverName'] ?? '-') as String;
              final receiverPhone = (d['receiverPhone'] ?? '-') as String;
              final toAddr = (d['receiverAddress'] ?? '-') as String;
              final img = (d['productImage'] ?? '') as String;
              final status = (d['status'] ?? 0) as int;

              String statusText;
              Color color;
              switch (status) {
                case 2:
                  statusText = 'กำลังไปรับสินค้า';
                  color = Colors.blue;
                  break;
                case 3:
                  statusText = 'กำลังจัดส่งสินค้า';
                  color = Colors.green;
                  break;
                default:
                  statusText = 'ไม่ทราบสถานะ';
                  color = Colors.grey;
              }

              return Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 3,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.pushNamed(
                    context,
                    '/rider_job_detail',
                    arguments: id,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (img.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              img,
                              width: double.infinity,
                              height: 160,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                height: 160,
                                color: Colors.grey.shade300,
                                child: const Center(
                                  child: Icon(
                                    Icons.image_not_supported,
                                    size: 40,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          'Shipment ID: $id',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('ผู้ส่ง: $sender'),
                        Text('ผู้รับ: $receiver'),
                        Text('โทร: $receiverPhone'),
                        Text(
                          'ที่อยู่: $toAddr',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.local_shipping, color: color, size: 20),
                            const SizedBox(width: 6),
                            Text(
                              statusText,
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
