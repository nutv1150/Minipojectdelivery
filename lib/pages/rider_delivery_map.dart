import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';

class RiderDeliveryMapPage extends StatefulWidget {
  final String shipmentId;
  const RiderDeliveryMapPage({super.key, required this.shipmentId});

  @override
  State<RiderDeliveryMapPage> createState() => _RiderDeliveryMapPageState();
}

class _RiderDeliveryMapPageState extends State<RiderDeliveryMapPage> {
  final mapController = MapController();
  StreamSubscription<DocumentSnapshot>? _shipmentSub;
  StreamSubscription<Position>? _posSub;
  LatLng? _riderPos, _receiverPos, _senderPos;
  bool _loading = true;

  final _db = FirebaseFirestore.instance;
  final _mapTilerKey = 'bIEb89hLc1C1ElJOC4u7'; // 🔑 ใส่ key ที่นี่

  @override
  void initState() {
    super.initState();
    _listenShipmentData();
    _startShare();
  }

  Future<void> _startShare() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw 'Location service ปิดอยู่';

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) throw 'ไม่ได้รับอนุญาตตำแหน่ง';
      }

      _posSub?.cancel();
      _posSub =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              distanceFilter: 5,
            ),
          ).listen((pos) {
            FirebaseFirestore.instance
                .collection('shipments')
                .doc(widget.shipmentId)
                .update({
                  'currentRiderLocation': GeoPoint(pos.latitude, pos.longitude),
                  'updatedAt': FieldValue.serverTimestamp(),
                });
            print('📍 แชร์พิกัด ${pos.latitude}, ${pos.longitude}');
          });
    } catch (e) {
      print('แชร์พิกัดล้มเหลว: $e');
    }
  }

  void _listenShipmentData() {
    _shipmentSub = _db
        .collection('shipments')
        .doc(widget.shipmentId)
        .snapshots()
        .listen((doc) {
          if (!doc.exists) return;
          final data = doc.data()!;
          final receiver = data['receiverLocation'];
          final sender = data['senderLocation'];
          final rider = data['currentRiderLocation'];

          setState(() {
            _receiverPos = receiver != null
                ? LatLng(receiver.latitude, receiver.longitude)
                : null;
            _senderPos = sender != null
                ? LatLng(sender.latitude, sender.longitude)
                : null;
            _riderPos = rider != null
                ? LatLng(rider.latitude, rider.longitude)
                : null;
            _loading = false;
          });

          // หยุดแชร์เมื่อจัดส่งเสร็จ
          if ((data['status'] ?? 0) == 4) {
            _posSub?.cancel();
            Navigator.popUntil(context, ModalRoute.withName('/rider_home'));
          }
        });
  }

  @override
  void dispose() {
    _shipmentSub?.cancel();
    _posSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final markers = <Marker>[];

    if (_senderPos != null) {
      markers.add(
        Marker(
          point: _senderPos!,
          width: 50,
          height: 50,
          child: const Icon(Icons.store, color: Colors.green, size: 40),
        ),
      );
    }

    if (_receiverPos != null) {
      markers.add(
        Marker(
          point: _receiverPos!,
          width: 50,
          height: 50,
          child: const Icon(Icons.location_pin, color: Colors.red, size: 42),
        ),
      );
    }

    if (_riderPos != null) {
      markers.add(
        Marker(
          point: _riderPos!,
          width: 60,
          height: 60,
          child: const Icon(
            Icons.delivery_dining,
            color: Colors.blueAccent,
            size: 48,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('ติดตามสถานะจัดส่ง')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : FlutterMap(
              mapController: mapController,
              options: MapOptions(
                initialCenter:
                    _riderPos ?? _senderPos ?? const LatLng(16.25, 103.25),
                initialZoom: 14.5,
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=$_mapTilerKey',
                  userAgentPackageName: 'com.flutter_features',
                ),
                MarkerLayer(markers: markers),
              ],
            ),
    );
  }
}
