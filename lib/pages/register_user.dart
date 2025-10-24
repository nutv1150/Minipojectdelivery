import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';
import '../services/auth_service.dart';
import '../services/supabase_service.dart';

class RegisterUserPage extends StatefulWidget {
  const RegisterUserPage({super.key});
  @override
  State<RegisterUserPage> createState() => _RegisterUserPageState();
}

class _RegisterUserPageState extends State<RegisterUserPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  // ── ที่อยู่ 2 จุด
  final _address1 = TextEditingController(); // บ้าน
  final _address2 = TextEditingController(); // ที่ทำงาน/ที่อยู่สำรอง

  // พิกัดของแต่ละที่อยู่
  LatLng? _picked1;
  LatLng? _picked2;
  GeoPoint? _geo1;
  GeoPoint? _geo2;

  bool _obscure1 = true;
  bool _obscure2 = true;
  bool _loading = false;

  File? _avatar;

  void _toast(String m, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(m), backgroundColor: error ? Colors.red : null),
      );

  Future<void> _pickAvatar() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (x != null) setState(() => _avatar = File(x.path));
  }

  /// เลือกพิกัดจากหน้าแผนที่ แล้วเซ็ตกลับให้ช่องที่เลือก
  Future<void> _pickMap({required int index}) async {
    final p = await Navigator.pushNamed(context, '/map_picker');
    if (p is LatLng) {
      setState(() {
        if (index == 1) {
          _picked1 = p;
          _geo1 = GeoPoint(p.latitude, p.longitude);
        } else {
          _picked2 = p;
          _geo2 = GeoPoint(p.latitude, p.longitude);
        }
      });
      _toast('เลือกพิกัดเรียบร้อย');
    } else {
      _toast('ยังไม่ได้เลือกพิกัด', error: true);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      // 1) สมัคร Firebase Auth
      final user = await AuthService.registerEmail(
        email: _email.text.trim(),
        password: _password.text.trim(),
      );
      final uid = user.uid;

      // 2) อัปโหลดรูปโปรไฟล์ไป Supabase
      String? photoUrl;
      if (_avatar != null) {
        photoUrl = await SupaService.uploadImage(
          bucket: 'user-uploads', // ชื่อ bucket ของคุณ
          path: 'users/$uid/profile.jpg',
          file: _avatar!,
        );
      }

      // 3) บันทึกโปรไฟล์ + ที่อยู่ 2 จุด ลง Firestore
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'uid': uid,
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'role': 'user',
        'photoUrl': photoUrl ?? '',
        'vehiclePhotoUrl': '',
        'licensePlate': '',
        // ที่อยู่ 2 จุด (เก็บเป็นฟิลด์แยกอ่านง่าย)
        'addressHome': _address1.text.trim(),
        'addressWork': _address2.text.trim(),
        'gpsHome': _geo1, // GeoPoint? (อาจเป็น null ได้)
        'gpsWork': _geo2, // GeoPoint? (อาจเป็น null ได้)
        // ถ้าชอบแบบ array ก็ทำเป็น: 'addresses': [{'label':'home','address':...,'gps':...}, ...]
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      _toast('สมัครสมาชิก (User) สำเร็จ');
      Navigator.pushReplacementNamed(context, '/user_home');
    } on FirebaseAuthException catch (e) {
      _toast(e.message ?? 'สมัครไม่สำเร็จ', error: true);
    } catch (e) {
      _toast(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _dec(String label, IconData icon, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.black54),
        suffixIcon: suffix,
        border: const UnderlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      );

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    _address1.dispose();
    _address2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFFFFF2ED);
    const red = Color(0xFFE74C3C);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: const Text('ลงทะเบียน'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Form(
            key: _form,
            child: Column(
              children: [
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: _pickAvatar,
                  child: CircleAvatar(
                    radius: 48,
                    backgroundColor: Colors.black12,
                    backgroundImage: _avatar != null
                        ? FileImage(_avatar!)
                        : null,
                    child: _avatar == null
                        ? const Icon(
                            Icons.camera_alt,
                            color: Colors.black45,
                            size: 32,
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _name,
                  decoration: _dec('ชื่อผู้ใช้', Icons.person),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกชื่อผู้ใช้' : null,
                ),
                const SizedBox(height: 10),

                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _dec('อีเมล', Icons.email),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกอีเมล' : null,
                ),
                const SizedBox(height: 10),

                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: _dec('เบอร์โทรศัพท์', Icons.phone),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกเบอร์โทรศัพท์' : null,
                ),
                const SizedBox(height: 10),

                TextFormField(
                  controller: _password,
                  obscureText: _obscure1,
                  decoration: _dec(
                    'รหัสผ่าน',
                    Icons.lock,
                    suffix: IconButton(
                      icon: Icon(
                        _obscure1 ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () => setState(() => _obscure1 = !_obscure1),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 6)
                      ? 'รหัสผ่านอย่างน้อย 6 ตัวอักษร'
                      : null,
                ),
                const SizedBox(height: 10),

                TextFormField(
                  controller: _confirm,
                  obscureText: _obscure2,
                  decoration: _dec(
                    'ยืนยันรหัสผ่าน',
                    Icons.lock,
                    suffix: IconButton(
                      icon: Icon(
                        _obscure2 ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () => setState(() => _obscure2 = !_obscure2),
                    ),
                  ),
                  validator: (v) =>
                      (v != _password.text) ? 'รหัสผ่านไม่ตรงกัน' : null,
                ),
                const SizedBox(height: 16),

                // ── ที่อยู่ 1 (บ้าน)
                TextFormField(
                  controller: _address1,
                  decoration: _dec(
                    'ที่อยู่ (บ้าน)',
                    Icons.home,
                    suffix: IconButton(
                      icon: const Icon(Icons.map),
                      onPressed: () => _pickMap(index: 1),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกที่อยู่ (บ้าน)' : null,
                ),
                if (_picked1 != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'พิกัดบ้าน: ${_picked1!.latitude.toStringAsFixed(6)}, ${_picked1!.longitude.toStringAsFixed(6)}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),

                // ── ที่อยู่ 2 (ที่ทำงาน/สำรอง) — ไม่บังคับ
                TextFormField(
                  controller: _address2,
                  decoration: _dec(
                    'ที่อยู่ 2 (ทำงาน/สำรอง) — ไม่บังคับ',
                    Icons.apartment,
                    suffix: IconButton(
                      icon: const Icon(Icons.map),
                      onPressed: () => _pickMap(index: 2),
                    ),
                  ),
                ),
                if (_picked2 != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'พิกัดที่อยู่ 2: ${_picked2!.latitude.toStringAsFixed(6)}, ${_picked2!.longitude.toStringAsFixed(6)}',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: red,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
                      elevation: 2,
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'ลงทะเบียน',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
