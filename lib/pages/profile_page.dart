import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic>? userData;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (doc.exists) {
        setState(() {
          userData = doc.data();
          loading = false;
        });
      } else {
        setState(() => loading = false);
      }
    } catch (e) {
      debugPrint('❌ Error loading profile: $e');
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (userData == null) {
      return const Scaffold(
        body: Center(child: Text('ไม่พบข้อมูลผู้ใช้ในฐานข้อมูล')),
      );
    }

    // 🔹 ดึงค่าจาก Firestore
    final role = userData?['role'] ?? 'user';
    final name = userData?['name'] ?? user?.displayName ?? 'ไม่มีชื่อ';
    final email = userData?['email'] ?? user?.email ?? '-';
    final phone = userData?['phone'] ?? '-';
    final address = userData?['address'] ?? '-';
    final photoUrl = userData?['photoUrl'] ?? user?.photoURL;
    final vehiclePhoto = userData?['vehiclePhotoUrl'] ?? '';
    final licensePlate = userData?['licensePlate'] ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('โปรไฟล์ของฉัน')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // ✅ รูปโปรไฟล์
            CircleAvatar(
              radius: 50,
              backgroundImage: (photoUrl != null && photoUrl != '')
                  ? NetworkImage(photoUrl)
                  : null,
              backgroundColor: Colors.teal.shade100,
              child: (photoUrl == null || photoUrl == '')
                  ? const Icon(Icons.person, size: 60, color: Colors.teal)
                  : null,
            ),
            const SizedBox(height: 16),

            // ✅ ชื่อ + อีเมล
            Text(
              name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(email, style: const TextStyle(color: Colors.grey)),

            const SizedBox(height: 16),
            const Divider(),

            // ✅ ข้อมูลทั่วไป
            ListTile(
              leading: const Icon(Icons.phone),
              title: const Text('เบอร์โทร'),
              subtitle: Text(phone),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.home),
              title: const Text('ที่อยู่'),
              subtitle: Text(address),
            ),

            // ✅ เฉพาะไรเดอร์เท่านั้น
            if (role == 'rider') ...[
              const SizedBox(height: 20),
              const Text(
                'ข้อมูลพาหนะ',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Colors.teal,
                ),
              ),
              const SizedBox(height: 12),

              // รูปรถ
              if (vehiclePhoto.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    vehiclePhoto,
                    height: 160,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.image_not_supported),
                  ),
                )
              else
                Container(
                  height: 160,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.motorcycle,
                    color: Colors.grey,
                    size: 60,
                  ),
                ),

              const SizedBox(height: 10),

              // ทะเบียนรถ
              Text(
                'ทะเบียนรถ: ${licensePlate.isNotEmpty ? licensePlate : '-'}',
                style: const TextStyle(fontSize: 15),
              ),
              const Divider(),
            ],

            const SizedBox(height: 16),

            // ✅ ปุ่มออกจากระบบ
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('ออกจากระบบ'),
              onTap: () async {
                await FirebaseAuth.instance.signOut();
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    '/login',
                    (_) => false,
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
