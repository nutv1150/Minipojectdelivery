// lib/pages/sender_shipments.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class SenderShipmentsPage extends StatefulWidget {
  const SenderShipmentsPage({super.key});

  @override
  State<SenderShipmentsPage> createState() => _SenderShipmentsPageState();
}

class _SenderShipmentsPageState extends State<SenderShipmentsPage> {
  int _statusFilter = 0; // 0 = ทั้งหมด, 1..4 = ตามสถานะ

  Query<Map<String, dynamic>> _baseQuery() {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final col = FirebaseFirestore.instance
        .collection('shipments')
        .where('senderId', isEqualTo: uid)
        .orderBy('createdAt', descending: true);

    if (_statusFilter == 0) return col;
    return col.where('status', isEqualTo: _statusFilter);
  }

  String _statusText(int s) => switch (s) {
    1 => 'รอไรเดอร์รับ',
    2 => 'ไรเดอร์รับงาน',
    3 => 'กำลังจัดส่ง',
    4 => 'สำเร็จ',
    _ => 'ไม่ทราบ',
  };

  Color _statusColor(int s) => switch (s) {
    1 => Colors.orange,
    2 => Colors.blue,
    3 => Colors.teal,
    4 => Colors.green,
    _ => Colors.grey,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('รายการส่งของของฉัน')),
      body: Column(
        children: [
          const SizedBox(height: 8),
          _FilterBar(
            value: _statusFilter,
            onChanged: (v) => setState(() => _statusFilter = v),
          ),
          const Divider(height: 1),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _baseQuery().snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(child: Text('เกิดข้อผิดพลาด: ${snap.error}'));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Center(child: Text('ยังไม่มีรายการ'));
                }

                return ListView.separated(
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final d = docs[i].data();
                    final id = docs[i].id;

                    final status = (d['status'] ?? 0) as int;
                    final receiverName = (d['receiverName'] ?? '') as String;
                    final receiverPhone = (d['receiverPhone'] ?? '') as String;
                    final senderAddress = (d['senderAddress'] ?? '') as String;
                    final receiverAddress =
                        (d['receiverAddress'] ?? '') as String;
                    final productImage = (d['productImage'] ?? '') as String;

                    return ListTile(
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: productImage.isEmpty
                            ? Container(
                                width: 56,
                                height: 56,
                                color: Colors.black12,
                                child: const Icon(Icons.inventory_2_outlined),
                              )
                            : Image.network(
                                productImage,
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 56,
                                  height: 56,
                                  color: Colors.black12,
                                  child: const Icon(Icons.broken_image),
                                ),
                              ),
                      ),
                      title: Text(
                        receiverName.isEmpty
                            ? '(ไม่ระบุชื่อผู้รับ)'
                            : receiverName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('โทร: $receiverPhone'),
                          Text(
                            'จาก: $senderAddress',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'ถึง: $receiverAddress',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _statusColor(status).withOpacity(.12),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _statusColor(status)),
                        ),
                        child: Text(
                          _statusText(status),
                          style: TextStyle(
                            color: _statusColor(status),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      onTap: () {
                        // ไปหน้าติดตาม/รายละเอียด
                        Navigator.pushNamed(
                          context,
                          '/track_shipment',
                          arguments: id, // ส่ง shipmentId
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _FilterBar({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final items = const <(int, String)>[
      (0, 'ทั้งหมด'),
      (1, 'รอรับ'),
      (2, 'รับงานแล้ว'),
      (3, 'กำลังส่ง'),
      (4, 'สำเร็จ'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: items.map((e) {
          final selected = value == e.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(e.$2),
              selected: selected,
              onSelected: (_) => onChanged(e.$1),
            ),
          );
        }).toList(),
      ),
    );
  }
}
