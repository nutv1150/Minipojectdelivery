import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:geocoding/geocoding.dart';

/// 🔑 ใส่ MapTiler API key ของคุณที่นี่
const String kMapTilerKey = 'bIEb89hLc1C1ElJOC4u7';

class MapPickerPage extends StatefulWidget {
  const MapPickerPage({super.key});

  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}

class _MapPickerPageState extends State<MapPickerPage> {
  final MapController _map = MapController();

  static const LatLng _initial = LatLng(13.7563, 100.5018); // กรุงเทพ
  LatLng _center = _initial;
  LatLng? _picked;
  String? _pickedAddress;

  @override
  void initState() {
    super.initState();
    _goToMyLocation();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('เลือกพิกัดบนแผนที่'),
        actions: [
          TextButton(
            onPressed: _picked == null
                ? null
                : () => Navigator.pop(context, {
                    'gps': _picked,
                    'address': _pickedAddress ?? 'ไม่ทราบชื่อสถานที่',
                  }),
            child: const Text('ยืนยันพิกัด'),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: 14.0,
              onTap: (tapPos, latLng) async {
                setState(() {
                  _picked = latLng;
                  _pickedAddress = null;
                });
                log('picked: ${latLng.latitude}, ${latLng.longitude}');

                // ✅ Reverse geocode หาชื่อสถานที่
                try {
                  final placemarks = await placemarkFromCoordinates(
                    latLng.latitude,
                    latLng.longitude,
                  );
                  if (placemarks.isNotEmpty) {
                    final p = placemarks.first;
                    final name =
                        '${p.name ?? ''} ${p.subLocality ?? ''} ${p.locality ?? ''} ${p.administrativeArea ?? ''}';
                    setState(() => _pickedAddress = name.trim());
                  }
                } catch (e) {
                  log('Reverse geocode error: $e');
                }
              },
            ),
            children: [
              _buildMapTilerLayer(), // ✅ ใช้ MapTiler
              if (_picked != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _picked!,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.location_on,
                        color: Colors.red,
                        size: 40,
                      ),
                    ),
                  ],
                ),
            ],
          ),

          // ปุ่มลอย
          Positioned(
            right: 12,
            bottom: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FloatingActionButton.small(
                  heroTag: 'gps',
                  tooltip: 'ตำแหน่งปัจจุบัน',
                  onPressed: _goToMyLocation,
                  child: const Icon(Icons.my_location),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.small(
                  heroTag: 'zin',
                  onPressed: () =>
                      _map.move(_map.camera.center, _map.camera.zoom + 1),
                  child: const Icon(Icons.add),
                ),
                const SizedBox(height: 10),
                FloatingActionButton.small(
                  heroTag: 'zout',
                  onPressed: () =>
                      _map.move(_map.camera.center, _map.camera.zoom - 1),
                  child: const Icon(Icons.remove),
                ),
              ],
            ),
          ),

          if (_picked != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: Colors.black.withOpacity(0.6),
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Text(
                      _pickedAddress ?? 'กำลังดึงชื่อสถานที่...',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '(${_picked!.latitude.toStringAsFixed(6)}, ${_picked!.longitude.toStringAsFixed(6)})',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// ✅ ใช้ MapTiler tiles
  TileLayer _buildMapTilerLayer() {
    if (kMapTilerKey.isEmpty) {
      // fallback ถ้าไม่มี key
      return TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        tileProvider: NetworkTileProvider(
          headers: {'User-Agent': 'flutter_features/1.0'},
        ),
      );
    }

    return TileLayer(
      urlTemplate:
          'https://api.maptiler.com/maps/streets/{z}/{x}/{y}.png?key=$kMapTilerKey',
      tileProvider: NetworkTileProvider(),
      userAgentPackageName: 'flutter_features/1.0',
    );
  }

  Future<void> _goToMyLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      final pos = await Geolocator.getCurrentPosition();
      final here = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _center = here;
        _picked = here;
      });
      _map.move(here, 17);

      // ✅ ดึงชื่อสถานที่อัตโนมัติ
      final placemarks = await placemarkFromCoordinates(
        here.latitude,
        here.longitude,
      );
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final name =
            '${p.name ?? ''} ${p.subLocality ?? ''} ${p.locality ?? ''} ${p.administrativeArea ?? ''}';
        setState(() => _pickedAddress = name.trim());
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('ไม่สามารถอ่านตำแหน่ง: $e')));
    }
  }
}
