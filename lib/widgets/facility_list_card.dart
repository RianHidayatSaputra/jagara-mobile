import 'package:flutter/material.dart';
import '../screens/health/facility_detail_screen.dart';

class FacilityListCard extends StatelessWidget {
  const FacilityListCard({super.key, required this.facility});
  final Map<String, dynamic> facility;

  @override
  Widget build(BuildContext context) {
    final name = (facility['name'] ?? 'Fasilitas kesehatan').toString();
    final type = facility['type']?.toString();
    final address = facility['address']?.toString();
    final distance = facility['distance_km']?.toString();
    final color = _typeColor(type);
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: const BorderSide(color: Color(0xFFE8ECEA)),
      ),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FacilityDetailScreen(facility: facility),
          ),
        ),
        borderRadius: BorderRadius.circular(19),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(Icons.local_hospital_rounded, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    if (type != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        _typeLabel(type),
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    if (address != null && address.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        address,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 11,
                          height: 1.3,
                        ),
                      ),
                    ],
                    if (distance != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.near_me_rounded, color: color, size: 14),
                          const SizedBox(width: 4),
                          Text(
                            '$distance km',
                            style: TextStyle(
                              color: color,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Icon(Icons.chevron_right_rounded, color: color, size: 23),
            ],
          ),
        ),
      ),
    );
  }

  static Color _typeColor(String? type) => switch (type) {
    'hospital' => const Color(0xFF6357C6),
    'clinic' => const Color(0xFF228B86),
    'puskesmas' => const Color(0xFF388A5A),
    'dentist' => const Color(0xFFCF8A2E),
    _ => const Color(0xFF7166D8),
  };

  static String _typeLabel(String type) => switch (type) {
    'hospital' => 'Rumah sakit',
    'clinic' => 'Klinik',
    'puskesmas' => 'Puskesmas',
    'dentist' => 'Dokter gigi',
    'other' => 'Fasilitas kesehatan',
    _ => type,
  };
}
