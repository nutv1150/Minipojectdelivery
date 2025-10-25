import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../utils/shipment_status.dart';

class ReceiverShipmentsListPage extends StatefulWidget {
  const ReceiverShipmentsListPage({super.key});

  @override
  State<ReceiverShipmentsListPage> createState() =>
      _ReceiverShipmentsListPageState();
}

class _ReceiverShipmentsListPageState extends State<ReceiverShipmentsListPage> {
  String? name;
  String? uid;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user = FirebaseAuth.instance.currentUser!;
    final db = FirebaseFirestore.instance;

    uid = user.uid;

    // ✅ ดึงชื่อจาก users/{uid}
    final userDoc = await db.collection('users').doc(uid).get();
    name = userDoc.data()?['name'] ?? '';

    print('🎯 Receiver name = $name');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (uid == null || name == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('รายการพัสดุที่กำลังจะได้รับ'),
        actions: [
          IconButton(
            icon: const Icon(Icons.location_pin),
            tooltip: 'ดูตำแหน่งพัสดุของฉัน',
            onPressed: () {
              Navigator.pushNamed(context, '/receiver_shipments');
            },
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('shipments')
            .where('receiverName', isEqualTo: name)
            .where('status', isLessThan: 4) // แสดงเฉพาะที่ยังไม่ถึง
            .orderBy('status')
            .snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('เกิดข้อผิดพลาด: ${snap.error}'));
          }

          final docs = snap.data?.docs ?? [];
          print('📦 รวมได้ ${docs.length} shipments สำหรับ $name');

          if (docs.isEmpty) {
            return const Center(child: Text('ยังไม่มีพัสดุที่กำลังจะมาถึงคุณ'));
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i];
              final data = d.data() as Map<String, dynamic>;
              final id = d.id;
              final sender = (data['senderAddress'] ?? '-') as String;
              final receiver = (data['receiverName'] ?? '-') as String;
              final phone = (data['receiverPhone'] ?? '-') as String;
              final img = (data['productImage'] ?? '') as String;
              final status = (data['status'] ?? 0) as int;

              return Material(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.pushNamed(
                    context,
                    '/track_shipment',
                    arguments: id,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: img.isNotEmpty
                              ? Image.network(
                                  img,
                                  width: 56,
                                  height: 56,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.image_not_supported,
                                    size: 40,
                                  ),
                                )
                              : Container(
                                  width: 56,
                                  height: 56,
                                  color: Colors.grey.shade200,
                                  child: const Icon(
                                    Icons.inventory_2_outlined,
                                    size: 32,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ผู้ส่ง: $sender',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                'ผู้รับ: $receiver ($phone)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.grey.shade700),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    ShipmentStatus.icon(status),
                                    size: 18,
                                    color: ShipmentStatus.color(status),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    ShipmentStatus.text(status),
                                    style: TextStyle(
                                      color: ShipmentStatus.color(status),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right),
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
