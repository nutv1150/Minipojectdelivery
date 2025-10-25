import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/auth_service.dart';
import '../services/supabase_service.dart';
import 'package:latlong2/latlong.dart';

class RegisterRiderPage extends StatefulWidget {
  const RegisterRiderPage({super.key});
  @override
  State<RegisterRiderPage> createState() => _RegisterRiderPageState();
}

class _RegisterRiderPageState extends State<RegisterRiderPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _plate = TextEditingController();
  final _address = TextEditingController();

  bool _obscure1 = true;
  bool _obscure2 = true;
  bool _loading = false;

  File? _riderPhoto;
  File? _vehiclePhoto;
  LatLng? _picked;
  GeoPoint? _pickedGeo;

  void _toast(String m, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(m), backgroundColor: error ? Colors.red : null),
      );

  Future<void> _pickRider() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (x != null) setState(() => _riderPhoto = File(x.path));
  }

  Future<void> _pickVehicle() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (x != null) setState(() => _vehiclePhoto = File(x.path));
  }

  /// ✅ เปิดหน้าเลือกพิกัด + ดึงชื่อสถานที่จาก map_picker
  Future<void> _pickMap() async {
    final result = await Navigator.pushNamed(context, '/map_picker');
    if (result is Map) {
      final LatLng p = result['gps'];
      final String address = result['address'] ?? 'ไม่ทราบชื่อสถานที่';

      setState(() {
        _picked = p;
        _pickedGeo = GeoPoint(p.latitude, p.longitude);
        _address.text = address; // ✅ ใส่ชื่อสถานที่อัตโนมัติ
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
      // ✅ สร้างผู้ใช้ใน Firebase Auth
      final cred = await AuthService.registerEmail(
        email: _email.text.trim(),
        password: _password.text.trim(),
      );
      final uid = cred.uid;

      // ✅ อัปโหลดรูปไป Supabase
      String? riderUrl;
      String? vehicleUrl;

      if (_riderPhoto != null) {
        riderUrl = await SupaService.uploadImage(
          bucket: 'user-uploads',
          path: 'riders/$uid/profile.jpg',
          file: _riderPhoto!,
        );
      }

      if (_vehiclePhoto != null) {
        vehicleUrl = await SupaService.uploadImage(
          bucket: 'user-uploads',
          path: 'riders/$uid/vehicle.jpg',
          file: _vehiclePhoto!,
        );
      }

      // ✅ บันทึกโปรไฟล์ลง Firestore
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'uid': uid,
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'address': _address.text.trim(),
        'role': 'rider',
        'licensePlate': _plate.text.trim(),
        'photoUrl': riderUrl ?? '',
        'vehiclePhotoUrl': vehicleUrl ?? '',
        'gpsLocation': _pickedGeo,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      _toast('สมัครสมาชิก (Rider) สำเร็จ');
      Navigator.pushReplacementNamed(context, '/rider_home');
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
    _plate.dispose();
    _address.dispose();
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
        title: const Text('ลงทะเบียน (Rider)'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Form(
            key: _form,
            child: Column(
              children: [
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _pickRider,
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 48,
                              backgroundColor: Colors.black12,
                              backgroundImage: _riderPhoto != null
                                  ? FileImage(_riderPhoto!)
                                  : null,
                              child: _riderPhoto == null
                                  ? const Icon(
                                      Icons.person,
                                      color: Colors.black45,
                                      size: 32,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 6),
                            const Text('รูปไรเดอร์'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: _pickVehicle,
                        child: Column(
                          children: [
                            Container(
                              width: 96,
                              height: 96,
                              decoration: BoxDecoration(
                                color: Colors.black12,
                                borderRadius: BorderRadius.circular(8),
                                image: _vehiclePhoto != null
                                    ? DecorationImage(
                                        image: FileImage(_vehiclePhoto!),
                                        fit: BoxFit.cover,
                                      )
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: _vehiclePhoto == null
                                  ? const Icon(
                                      Icons.motorcycle,
                                      color: Colors.black45,
                                      size: 32,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 6),
                            const Text('รูปรถ'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _name,
                  decoration: _dec('ชื่อ', Icons.person),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกชื่อ' : null,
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
                const SizedBox(height: 10),

                TextFormField(
                  controller: _plate,
                  decoration: _dec('ทะเบียนรถ', Icons.confirmation_number),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกทะเบียนรถ' : null,
                ),
                const SizedBox(height: 10),

                // ✅ ช่องที่อยู่ (กรอกอัตโนมัติเมื่อเลือกพิกัด)
                TextFormField(
                  controller: _address,
                  decoration: _dec(
                    'ที่อยู่ (จะกรอกให้อัตโนมัติเมื่อเลือกแผนที่)',
                    Icons.home,
                    suffix: IconButton(
                      icon: const Icon(Icons.map),
                      onPressed: _pickMap,
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกที่อยู่' : null,
                ),

                if (_picked != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'พิกัด: ${_picked!.latitude.toStringAsFixed(6)}, ${_picked!.longitude.toStringAsFixed(6)}',
                      style: const TextStyle(fontSize: 13),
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
