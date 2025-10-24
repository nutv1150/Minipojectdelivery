import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class RiderJobsPage extends StatefulWidget {
  const RiderJobsPage({super.key});

  @override
  State<RiderJobsPage> createState() => _RiderJobsPageState();
}

class _RiderJobsPageState extends State<RiderJobsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final waitingQuery = FirebaseFirestore.instance
        .collection('shipments')
        .where('status', isEqualTo: 1) // รอไรเดอร์รับ
        .orderBy('createdAt', descending: true);

    final myActiveQuery = FirebaseFirestore.instance
        .collection('shipments')
        .where('riderId', isEqualTo: uid)
        .where('status', whereIn: [2, 3]) // งานที่ยังไม่จบ
        .orderBy('updatedAt', descending: true);

    return Scaffold(
      appBar: AppBar(
        title: const Text('งานของไรเดอร์'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'งานรอรับ'),
            Tab(text: 'งานของฉัน'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          _JobsList(query: waitingQuery, showAccept: true),
          _JobsList(query: myActiveQuery, showAccept: false),
        ],
      ),
    );
  }
}

class _JobsList extends StatelessWidget {
  final Query<Map<String, dynamic>> query;
  final bool showAccept;
  const _JobsList({required this.query, required this.showAccept});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: query.snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('ผิดพลาด: ${snap.error}'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(child: Text('ไม่มีรายการ'));
        }

        return ListView.separated(
          itemCount: docs.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final id = docs[i].id;
            final d = docs[i].data();
            final receiverName = (d['receiverName'] ?? '') as String;
            final productImage = (d['productImage'] ?? '') as String;
            final senderAddress = (d['senderAddress'] ?? '') as String;
            final receiverAddress = (d['receiverAddress'] ?? '') as String;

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
                receiverName.isEmpty ? '(ไม่ระบุชื่อผู้รับ)' : receiverName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
              trailing: showAccept
                  ? ElevatedButton(
                      onPressed: () => _acceptJob(context, id),
                      child: const Text('รับงาน'),
                    )
                  : IconButton(
                      onPressed: () => Navigator.pushNamed(
                        context,
                        '/rider_job_detail',
                        arguments: id,
                      ),
                      icon: const Icon(Icons.open_in_new),
                      tooltip: 'เปิดรายละเอียด',
                    ),
              onTap: () => Navigator.pushNamed(
                context,
                '/rider_job_detail',
                arguments: id,
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _acceptJob(BuildContext context, String shipmentId) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final ref = FirebaseFirestore.instance
        .collection('shipments')
        .doc(shipmentId);

    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) {
          throw 'เอกสารหายไปแล้ว';
        }
        final data = snap.data() as Map<String, dynamic>;
        // อนุญาตรับงานเฉพาะ status=1 และยังไม่มี rider
        if ((data['status'] ?? 0) != 1 ||
            (data['riderId'] ?? '').toString().isNotEmpty) {
          throw 'งานนี้ถูกคนอื่นรับไปแล้ว';
        }
        tx.update(ref, {
          'riderId': uid,
          'status': 2, // ไรเดอร์รับงาน
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('รับงานเรียบร้อย')));
        Navigator.pushNamed(
          context,
          '/rider_job_detail',
          arguments: shipmentId,
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('รับงานไม่สำเร็จ: $e')));
    }
  }
}
