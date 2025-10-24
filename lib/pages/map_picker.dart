import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// 🔑 Longdo API Key (มีคีย์ค่อยสลับไปใช้ได้จากเมนู)
const String kLongdoApiKey = '5e5d1df7fa353a596ab50728a554578f';

enum MapProvider { longdo, osm }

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

  // 👉 เริ่มด้วย OSM เพื่อให้ “ไม่เทา” แน่นอน
  MapProvider _provider = MapProvider.osm;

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
          // สลับ Provider ได้จากเมนู (OSM / Longdo)
          PopupMenuButton<MapProvider>(
            initialValue: _provider,
            onSelected: (v) => setState(() => _provider = v),
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: MapProvider.osm,
                child: Text('ใช้ OSM (แนะนำถ้าขึ้นจอเทา)'),
              ),
              const PopupMenuItem(
                value: MapProvider.longdo,
                child: Text('ใช้ Longdo Map'),
              ),
            ],
            icon: const Icon(Icons.layers),
          ),
          TextButton(
            onPressed: _picked == null
                ? null
                : () => Navigator.pop(context, _picked),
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
              onTap: (tapPos, latLng) {
                setState(() => _picked = latLng);
                log('picked: ${latLng.latitude}, ${latLng.longitude}');
              },
            ),
            children: [
              _buildTileLayer(), // ⬅️ ใช้ provider ที่เลือก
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
                color: Colors.black.withOpacity(0.5),
                padding: const EdgeInsets.all(8),
                child: Text(
                  'พิกัด: ${_picked!.latitude.toStringAsFixed(6)}, ${_picked!.longitude.toStringAsFixed(6)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// แยกสร้าง TileLayer ตาม provider ที่เลือก
  TileLayer _buildTileLayer() {
    if (_provider == MapProvider.longdo && kLongdoApiKey.isNotEmpty) {
      // ✅ Longdo (ต้องมีคีย์ และอินเทอร์เน็ต)
      return TileLayer(
        urlTemplate:
            'https://tile.longdo.com/maptile.php?key=$kLongdoApiKey&z={z}&x={x}&y={y}&layer=smart',
        tileProvider: NetworkTileProvider(
          headers: {
            'User-Agent': 'flutter_features/1.0 (contact: tun543422@gmail.com)',
          },
        ),
      );
    }

    // ✅ OSM (ฟรี เสถียร ใช้เป็น fallback)
    return TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      tileProvider: NetworkTileProvider(
        headers: {
          // ใส่ UA กันโดนบล็อก
          'User-Agent': 'flutter_features/1.0 (contact: tun543422@gmail.com)',
        },
      ),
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
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('ไม่สามารถอ่านตำแหน่ง: $e')));
    }
  }
}
