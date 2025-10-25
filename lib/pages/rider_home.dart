// lib/pages/rider_home.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class RiderHomePage extends StatefulWidget {
  const RiderHomePage({super.key});

  @override
  State<RiderHomePage> createState() => _RiderHomePageState();
}

class _RiderHomePageState extends State<RiderHomePage> {
  Future<void> _logout() async {
    await AuthService.signOut();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  Future<void> _openDetailByIdDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('เปิดงานด้วยรหัส Shipment'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Shipment ID',
            hintText: 'เช่น a1b2c3...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ยกเลิก'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('เปิด'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty && mounted) {
      Navigator.pushNamed(
        context,
        '/rider_job_detail',
        arguments: ctrl.text.trim(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final uid = user.uid;

    // งานที่ยังไม่จบของไรเดอร์คนนี้ (status 2/3)
    final activeQuery = FirebaseFirestore.instance
        .collection('shipments')
        .where('riderId', isEqualTo: uid)
        .where('status', whereIn: [2, 3])
        // หมายเหตุ: ถ้าอยาก orderBy('updatedAt') ให้สร้าง composite index ก่อน
        // .orderBy('updatedAt', descending: true)
        .limit(1);

    return Scaffold(
      appBar: AppBar(
        title: const Text('หน้าหลักไรเดอร์'),
        actions: [
          IconButton(
            tooltip: 'ออกจากระบบ',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, '/profile'),
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.teal.shade100,
                    backgroundImage: (user?.photoURL != null)
                        ? NetworkImage(user!.photoURL!)
                        : null,
                    child: (user?.photoURL == null)
                        ? const Icon(Icons.person, color: Colors.teal, size: 30)
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.displayName?.isNotEmpty == true
                            ? 'สวัสดี, ${user!.displayName}'
                            : (user?.email ?? 'ผู้ใช้'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        user?.email ?? '',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // การ์ดงานที่กำลังทำ
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: activeQuery.snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return _InfoCard(
                    title: 'งานที่กำลังทำ',
                    child: Text(
                      'โหลดรายการไม่ได้: ${snap.error}',
                      style: const TextStyle(color: Colors.red),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const _InfoCard(
                    title: 'งานที่กำลังทำ',
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: LinearProgressIndicator(),
                    ),
                  );
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const _InfoCard(
                    title: 'งานที่กำลังทำ',
                    child: Text('ยังไม่มีงานที่กำลังทำ'),
                  );
                }

                final d = docs.first.data();
                final id = docs.first.id;
                final receiver = (d['receiverName'] ?? '-') as String;
                final toAddr = (d['receiverAddress'] ?? '-') as String;
                final status = (d['status'] ?? 0) as int;

                String statusText;
                switch (status) {
                  case 2:
                    statusText = 'กำลังไปรับสินค้า';
                    break;
                  case 3:
                    statusText = 'กำลังจัดส่งสินค้า';
                    break;
                  default:
                    statusText = 'ไม่ทราบสถานะ';
                }

                return _InfoCard(
                  title: 'งานที่กำลังทำ',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Shipment: $id',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text('ผู้รับ: $receiver'),
                      Text(
                        'ปลายทาง: $toAddr',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Chip(label: Text(statusText)),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => Navigator.pushNamed(
                            context,
                            '/rider_job_detail',
                            arguments: id,
                          ),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('ไปต่อที่หน้ารายละเอียดงาน'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 8),

            // เมนูหลัก
            Expanded(
              child: GridView(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.1,
                ),
                children: [
                  _Tile(
                    icon: Icons.assignment_turned_in_outlined,
                    label: 'ดูงานทั้งหมด',
                    color: Colors.indigo,
                    onTap: () => Navigator.pushNamed(context, '/rider_jobs'),
                  ),
                  _Tile(
                    icon: Icons.inventory_2_outlined,
                    label: 'งานที่รับมาแล้ว',
                    color: Colors.deepPurple,
                    onTap: () =>
                        Navigator.pushNamed(context, '/rider_accepted_jobs'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _InfoCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _Tile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withOpacity(.08),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 40, color: color),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
