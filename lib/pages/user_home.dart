// lib/pages/user_home.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';

class UserHomePage extends StatelessWidget {
  const UserHomePage({super.key});

  Future<void> _logout(BuildContext context) async {
    await AuthService.signOut();
    if (context.mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  Future<void> _gotoTrackDialog(BuildContext context) async {
    final idCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('ติดตามพัสดุ'),
        content: TextField(
          controller: idCtrl,
          decoration: const InputDecoration(
            labelText: 'Shipment ID',
            hintText: 'กรอกรหัสเอกสารใน Firestore',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ยกเลิก'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('ติดตาม'),
          ),
        ],
      ),
    );
    if (ok == true && idCtrl.text.trim().isNotEmpty && context.mounted) {
      Navigator.pushNamed(
        context,
        '/track_shipment',
        arguments: idCtrl.text.trim(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('หน้าหลักผู้ใช้'),
        actions: [
          IconButton(
            tooltip: 'ออกจากระบบ',
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // header
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: Colors.teal.shade100,
                  child: const Icon(Icons.person, color: Colors.teal),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    user?.displayName?.isNotEmpty == true
                        ? 'สวัสดี, ${user!.displayName}'
                        : (user?.email ?? 'ผู้ใช้'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            Expanded(
              child: GridView(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.1,
                ),
                children: [
                  _HomeTile(
                    icon: Icons.add_box_outlined,
                    label: 'สร้าง Shipment',
                    color: Colors.indigo,
                    onTap: () =>
                        Navigator.pushNamed(context, '/create_shipment'),
                  ),
                  _HomeTile(
                    icon: Icons.inbox_outlined,
                    label: 'รายการของฉัน',
                    color: Colors.deepPurple,
                    onTap: () => Navigator.pushNamed(context, '/my_shipments'),
                  ),
                  _HomeTile(
                    icon: Icons.map_outlined,
                    label: 'เลือกพิกัด',
                    color: Colors.teal,
                    onTap: () => Navigator.pushNamed(context, '/map_picker'),
                  ),
                  _HomeTile(
                    icon: Icons.search,
                    label: 'ติดตามพัสดุ',
                    color: Colors.orange,
                    onTap: () => _gotoTrackDialog(context),
                  ),
                  _HomeTile(
                    icon: Icons.person_pin_circle_outlined,
                    label: 'โปรไฟล์/ที่อยู่',
                    color: Colors.pink,
                    onTap: () => Navigator.pushNamed(context, '/register_user'),
                  ),
                  _HomeTile(
                    icon: Icons.logout,
                    label: 'ออกจากระบบ',
                    color: Colors.grey,
                    onTap: () => _logout(context),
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

class _HomeTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _HomeTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withOpacity(0.08),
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
