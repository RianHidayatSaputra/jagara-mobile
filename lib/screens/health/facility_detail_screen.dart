import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../theme/app_colors.dart';
import '../../widgets/bottom_safe_body.dart';

class FacilityDetailScreen extends StatelessWidget {
  const FacilityDetailScreen({super.key, required this.facility});

  final Map<String, dynamic> facility;

  @override
  Widget build(BuildContext context) {
    final name = (facility['name'] ?? 'Fasilitas kesehatan').toString();
    final address = facility['address']?.toString();
    final phone = facility['phone']?.toString();
    final point = _coordinates(facility);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Detail faskes'),
      ),
      body: BottomSafeBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF5149B8), Color(0xFF8378E6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .2),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.local_hospital_rounded,
                      color: Colors.white,
                      size: 25,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _typeLabel(facility['type']?.toString()),
                          style: const TextStyle(
                            color: Color(0xFFE8E5FF),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            height: 1.2,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 17),
            _sectionTitle('Lokasi faskes'),
            const SizedBox(height: 8),
            if (point == null)
              Container(
                height: 190,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F3F8),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.location_off_rounded,
                      color: Color(0xFF777F91),
                      size: 32,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Koordinat lokasi tidak tersedia dari API.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              )
            else
              _FacilityMap(point: point, name: name),
            const SizedBox(height: 15),
            _sectionTitle('Informasi'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: const Color(0xFFE8ECEA)),
              ),
              child: Column(
                children: [
                  if (address != null && address.isNotEmpty)
                    _InfoRow(
                      icon: Icons.place_outlined,
                      label: 'Alamat',
                      value: address,
                    ),
                  if (facility['distance_km'] != null)
                    _InfoRow(
                      icon: Icons.near_me_outlined,
                      label: 'Jarak',
                      value: '${facility['distance_km']} km (garis lurus)',
                    ),
                  if (phone != null && phone.isNotEmpty)
                    _InfoRow(
                      icon: Icons.phone_outlined,
                      label: 'Telepon',
                      value: phone,
                    ),
                  if (facility['location_accuracy'] != null)
                    _InfoRow(
                      icon: Icons.my_location_rounded,
                      label: 'Akurasi lokasi',
                      value: facility['location_accuracy'].toString(),
                    ),
                  if (facility['source'] != null)
                    _InfoRow(
                      icon: Icons.dataset_outlined,
                      label: 'Sumber data',
                      value: facility['source'].toString(),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Jarak pada data adalah garis lurus, bukan rute jalan. Ketersediaan IGD tidak realtime.',
              style: TextStyle(
                color: Colors.black54,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static LatLng? _coordinates(Map<String, dynamic> data) {
    final latitude = _number(data['latitude'] ?? data['lat']);
    final longitude = _number(data['longitude'] ?? data['lon'] ?? data['lng']);
    if (latitude == null || longitude == null) return null;
    if (latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return null;
    }
    return LatLng(latitude, longitude);
  }

  static double? _number(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static String _typeLabel(String? type) => switch (type) {
    'hospital' => 'Rumah sakit',
    'clinic' => 'Klinik',
    'puskesmas' => 'Puskesmas',
    'dentist' => 'Dokter gigi',
    'other' => 'Fasilitas kesehatan',
    _ => type ?? 'Fasilitas kesehatan',
  };

  Widget _sectionTitle(String title) => Text(
    title,
    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
  );
}

class _FacilityMap extends StatelessWidget {
  const _FacilityMap({required this.point, required this.name});
  final LatLng point;
  final String name;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: SizedBox(
      height: 265,
      child: FlutterMap(
        options: MapOptions(initialCenter: point, initialZoom: 15),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.jagara',
            maxZoom: 19,
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: point,
                width: 54,
                height: 58,
                child: Tooltip(
                  message: name,
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: Color(0xFFE64F60),
                    size: 48,
                    shadows: [Shadow(color: Colors.white, blurRadius: 4)],
                  ),
                ),
              ),
            ],
          ),
          RichAttributionWidget(
            alignment: AttributionAlignment.bottomRight,
            attributions: [
              TextSourceAttribution('© OpenStreetMap contributors'),
            ],
          ),
        ],
      ),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF7166D8), size: 19),
        const SizedBox(width: 10),
        SizedBox(
          width: 91,
          child: Text(
            label,
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
