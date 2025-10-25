// lib/pages/create_shipment.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:latlong2/latlong.dart';

class ShipmentStatus {
  static const int waitingRider = 1;
  static const int riderAccepted = 2;
  static const int onDelivery = 3;
  static const int delivered = 4;
}

class CreateShipmentPage extends StatefulWidget {
  const CreateShipmentPage({super.key});
  @override
  State<CreateShipmentPage> createState() => _CreateShipmentPageState();
}

class _CreateShipmentPageState extends State<CreateShipmentPage> {
  final _form = GlobalKey<FormState>();
  final _receiverName = TextEditingController();
  final _receiverPhone = TextEditingController();
  final _note = TextEditingController();
  final _senderAddress = TextEditingController();
  final _receiverAddress = TextEditingController();

  GeoPoint? _senderGeo;
  GeoPoint? _receiverGeo;
  File? _productImage;
  bool _loading = false;

  Map<String, dynamic>? receiver;
  String? selectedAddress;

  void _toast(String m, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), backgroundColor: error ? Colors.red : null),
    );
  }

  Future<void> _pickProductImage() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (x != null) setState(() => _productImage = File(x.path));
  }

  Future<void> _pickLocation({required bool forSender}) async {
    final result = await Navigator.pushNamed(context, '/map_picker');
    if (result is Map && result['gps'] is LatLng) {
      final LatLng p = result['gps'];
      final String address = result['address'] ?? 'ไม่ทราบชื่อสถานที่';
      final g = GeoPoint(p.latitude, p.longitude);

      setState(() {
        if (forSender) {
          _senderGeo = g;
          _senderAddress.text = address;
        } else {
          _receiverGeo = g;
          _receiverAddress.text = address;
        }
      });
      _toast('เลือกพิกัดเรียบร้อย');
    } else {
      _toast('ยังไม่ได้เลือกพิกัด', error: true);
    }
  }

  Future<void> _findReceiver() async {
    final phone = _receiverPhone.text.trim();
    if (phone.isEmpty) {
      _toast('กรุณากรอกเบอร์โทรผู้รับ', error: true);
      return;
    }

    final q = await FirebaseFirestore.instance
        .collection('users')
        .where('phone', isEqualTo: phone)
        .limit(1)
        .get();

    if (q.docs.isEmpty) {
      _toast('ไม่พบผู้รับจากเบอร์นี้', error: true);
      setState(() {
        receiver = null;
        selectedAddress = null;
      });
      return;
    }

    final doc = q.docs.first;
    setState(() {
      receiver = doc.data();
      receiver!['id'] = doc.id; // ✅ เก็บ UID ของผู้รับ
      selectedAddress = null;
      _receiverName.text = receiver!['name'] ?? '';
    });
  }

  Future<String?> _uploadToSupabase(File file) async {
    try {
      final supabase = Supabase.instance.client;
      const bucket = 'user-uploads';
      final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anonymous';
      final path =
          'shipments/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';

      await supabase.storage
          .from(bucket)
          .upload(
            path,
            file,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );

      return supabase.storage.from(bucket).getPublicUrl(path);
    } catch (e) {
      _toast('อัปโหลดรูปไม่สำเร็จ: $e', error: true);
      return null;
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_senderGeo == null || _receiverGeo == null) {
      _toast('กรุณาเลือกพิกัด ต้นทาง/ปลายทาง ให้ครบ', error: true);
      return;
    }

    setState(() => _loading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        _toast('ยังไม่ได้เข้าสู่ระบบ', error: true);
        return;
      }

      String productImageUrl = '';
      if (_productImage != null) {
        final url = await _uploadToSupabase(_productImage!);
        if (url != null) productImageUrl = url;
      }

      final ref = FirebaseFirestore.instance.collection('shipments').doc();

      await ref.set({
        'id': ref.id,
        'senderId': uid,
        'receiverId': receiver?['id'] ?? receiver?['uid'] ?? '', // ✅ แก้แล้ว
        'receiverName': _receiverName.text.trim(),
        'receiverPhone': _receiverPhone.text.trim(),
        'receiverAddress': selectedAddress ?? _receiverAddress.text.trim(),
        'senderAddress': _senderAddress.text.trim(),
        'senderLocation': _senderGeo,
        'receiverLocation': _receiverGeo,
        'productImage': productImageUrl,
        'status': ShipmentStatus.waitingRider,
        'riderId': '',
        'currentRiderLocation': null,
        'note': _note.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _toast('สร้างรายการส่งสินค้าเรียบร้อย');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _toast('บันทึกไม่สำเร็จ: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
        title: const Text('สร้างรายการส่งสินค้า'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: InkWell(
                    onTap: _pickProductImage,
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 48,
                          backgroundColor: Colors.black12,
                          backgroundImage: _productImage != null
                              ? FileImage(_productImage!)
                              : null,
                          child: _productImage == null
                              ? const Icon(
                                  Icons.camera_alt,
                                  color: Colors.black45,
                                )
                              : null,
                        ),
                        const SizedBox(height: 6),
                        const Text('เลือกรูปสินค้า'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'ข้อมูลผู้รับ',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _receiverPhone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'เบอร์โทรผู้รับ',
                          prefixIcon: Icon(Icons.phone),
                        ),
                        validator: (v) => (v == null || v.isEmpty)
                            ? 'กรอกเบอร์โทรผู้รับ'
                            : null,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.search),
                      tooltip: 'ค้นหาผู้รับ',
                      onPressed: _findReceiver,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _receiverName,
                  decoration: const InputDecoration(
                    labelText: 'ชื่อผู้รับ',
                    prefixIcon: Icon(Icons.person),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'กรอกชื่อผู้รับ' : null,
                ),

                if (receiver != null) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: selectedAddress,
                    hint: const Text('เลือกที่อยู่ผู้รับ'),
                    items:
                        (() {
                              final items = <Map<String, String>>[];
                              if (receiver!['addressHome'] != null) {
                                items.add({
                                  'label': 'บ้าน',
                                  'address': receiver!['addressHome'],
                                });
                              }
                              if (receiver!['addressWork'] != null) {
                                items.add({
                                  'label': 'ที่ทำงาน',
                                  'address': receiver!['addressWork'],
                                });
                              }
                              return items;
                            })()
                            .map<DropdownMenuItem<String>>(
                              (addr) => DropdownMenuItem<String>(
                                value: addr['address'],
                                child: Text(
                                  '${addr['label']} - ${addr['address']}',
                                ),
                              ),
                            )
                            .toList(),
                    onChanged: (v) {
                      setState(() {
                        selectedAddress = v;
                        _receiverAddress.text = v ?? '';
                      });

                      if (v != null && receiver != null) {
                        GeoPoint? geo;
                        if (v == receiver!['addressHome'] &&
                            receiver!['gpsHome'] != null) {
                          final gps = receiver!['gpsHome'];
                          if (gps is GeoPoint) geo = gps;
                        } else if (v == receiver!['addressWork'] &&
                            receiver!['gpsWork'] != null) {
                          final gps = receiver!['gpsWork'];
                          if (gps is GeoPoint) geo = gps;
                        }

                        if (geo != null) {
                          setState(() => _receiverGeo = geo);
                          _toast('เลือกพิกัดปลายทางจากที่อยู่แล้ว');
                        } else {
                          _toast('ไม่พบพิกัดในข้อมูลผู้รับ', error: true);
                        }
                      }
                    },
                  ),
                ],
                const SizedBox(height: 20),

                const Text(
                  'ต้นทาง',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _senderAddress,
                  decoration: InputDecoration(
                    labelText: 'ที่อยู่ต้นทาง',
                    prefixIcon: const Icon(Icons.location_on),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.map),
                      onPressed: () => _pickLocation(forSender: true),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _senderGeo == null
                      ? 'ยังไม่เลือกพิกัดต้นทาง'
                      : 'พิกัด: ${_senderGeo!.latitude.toStringAsFixed(6)}, ${_senderGeo!.longitude.toStringAsFixed(6)}',
                  style: const TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 16),
                const Text(
                  'รายละเอียดเพิ่มเติม',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                TextFormField(
                  controller: _note,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'รายละเอียดเพิ่มเติม (ถ้ามี)',
                    prefixIcon: Icon(Icons.notes),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: red,
                      foregroundColor: Colors.white,
                      shape: const StadiumBorder(),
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
                        : const Text('สร้างรายการส่งสินค้า'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
