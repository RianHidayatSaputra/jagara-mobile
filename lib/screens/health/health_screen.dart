import 'package:flutter/material.dart';
import '../../services/air_quality_index.dart';
import '../../services/api_client.dart';
import '../../services/location_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/facility_list_card.dart';
import '../../widgets/info_card.dart';
import '../../widgets/page_scaffold.dart';

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});
  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiClient();
  Map<String, dynamic>? air;
  List<dynamic> facilities = const [];
  String? airError;
  String? facilityError;
  int radius = 5000;
  String? type;
  bool loadingAir = true;
  bool loadingFacilities = true;
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await Future.wait([_loadAir(), _loadFacilities()]);
  }

  Future<void> _loadAir() async {
    setState(() {
      loadingAir = true;
      airError = null;
    });
    try {
      try {
        await LocationService.instance.updateServer();
      } on LocationServiceException {
        // Air quality can still use the last saved location.
      }
      final result = await _api.get('/air-quality');
      final data = ApiClient.dataOf(result);
      if (data != null && data['european_aqi'] == null) {
        final lat = double.tryParse('${data['latitude']}');
        final lon = double.tryParse('${data['longitude']}');
        if (lat != null && lon != null) {
          data['european_aqi'] = await fetchEuropeanAqi(lat, lon);
        }
      }
      if (mounted) setState(() => air = data);
    } on ApiException catch (e) {
      if (mounted) setState(() => airError = e.message);
    } finally {
      if (mounted) setState(() => loadingAir = false);
    }
  }

  Future<void> _loadFacilities() async {
    setState(() {
      loadingFacilities = true;
      facilityError = null;
    });
    try {
      final result = await _api.get(
        '/faskes/nearby',
        query: {'radius_m': '$radius', 'type': ?type},
      );
      if (mounted) setState(() => facilities = ApiClient.listOf(result));
    } on ApiException catch (e) {
      if (mounted) setState(() => facilityError = e.message);
    } finally {
      if (mounted) setState(() => loadingFacilities = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: AppColors.forest,
    onRefresh: _load,
    child: PageScaffold(
      title: 'Sehat',
      subtitle: 'Pantau lingkungan dan temukan layanan kesehatan sekitar.',
      children: [
        _healthHero(),
        const SizedBox(height: 18),
        const _HealthSectionTitle(
          icon: Icons.air_rounded,
          title: 'Kualitas udara',
          color: Color(0xFF2B9B82),
        ),
        const SizedBox(height: 9),
        if (loadingAir)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),
          )
        else if (air != null)
          _AirQualityCard(data: air!)
        else
          InfoCard(
            icon: Icons.air_rounded,
            title: 'Kualitas udara tidak tersedia',
            body: airError ?? 'API belum mengembalikan data kualitas udara.',
          ),
        const SizedBox(height: 23),
        const _HealthSectionTitle(
          icon: Icons.location_on_rounded,
          title: 'Faskes terdekat',
          color: Color(0xFF7166D8),
        ),
        const SizedBox(height: 9),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: const Color(0xFFF4F2FF),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE6E2FF)),
          ),
          child: const Row(
            children: [
              Icon(Icons.tune_rounded, color: Color(0xFF7166D8)),
              SizedBox(width: 9),
              Text(
                'Atur pencarian',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: radius,
                decoration: const InputDecoration(labelText: 'Radius (meter)'),
                items: const [5000, 10000, 20000]
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text('$value m'),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => radius = value);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String?>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Jenis'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Semua')),
                  DropdownMenuItem(
                    value: 'hospital',
                    child: Text('Rumah sakit'),
                  ),
                  DropdownMenuItem(value: 'clinic', child: Text('Klinik')),
                  DropdownMenuItem(
                    value: 'puskesmas',
                    child: Text('Puskesmas'),
                  ),
                  DropdownMenuItem(
                    value: 'dentist',
                    child: Text('Dokter gigi'),
                  ),
                  DropdownMenuItem(value: 'other', child: Text('Lainnya')),
                ],
                onChanged: (value) => setState(() => type = value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: loadingFacilities ? null : _loadFacilities,
          icon: const Icon(Icons.search_rounded),
          label: const Text('Cari faskes'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF7166D8),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
        if (loadingFacilities)
          const Padding(
            padding: EdgeInsets.all(18),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (facilityError != null)
          InfoCard(
            icon: Icons.location_off_rounded,
            title: 'Faskes belum termuat',
            body: facilityError!,
          ),
        if (!loadingFacilities && facilityError == null && facilities.isEmpty)
          const EmptyState(
            icon: Icons.location_searching_rounded,
            title: 'Belum ada faskes ditemukan',
            text: 'Coba pilih radius atau jenis fasilitas yang berbeda.',
          ),
        if (!loadingFacilities && facilityError == null)
          ...facilities.whereType<Map<String, dynamic>>().map(
            (facility) => FacilityListCard(facility: facility),
          ),
        const Text(
          'Sumber faskes: Kemenkes/SIRS. Jarak adalah garis lurus, bukan rute jalan; ketersediaan IGD tidak realtime.',
          style: TextStyle(color: Colors.black54, fontSize: 12),
        ),
      ],
    ),
  );

  Widget _healthHero() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF087E68), Color(0xFF35B991), Color(0xFF8BDFB0)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [
        BoxShadow(
          color: Color(0x24118B6F),
          blurRadius: 20,
          offset: Offset(0, 9),
        ),
      ],
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'JAGA DIRI, JAGA SEKITAR',
                style: TextStyle(
                  color: Color(0xFFD8FFF0),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .7,
                ),
              ),
              SizedBox(height: 9),
              Text(
                'Sehat dimulai\ndari informasi.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  height: 1.12,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 7),
              Text(
                'Data udara dan fasilitas kesehatan di sekitar Anda.',
                style: TextStyle(
                  color: Color(0xFFE6FFF4),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        AnimatedBuilder(
          animation: _float,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, -5 * _float.value),
            child: child,
          ),
          child: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .2),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .4)),
            ),
            child: const Icon(
              Icons.health_and_safety_rounded,
              color: Colors.white,
              size: 35,
            ),
          ),
        ),
      ],
    ),
  );
}

class _HealthSectionTitle extends StatelessWidget {
  const _HealthSectionTitle({
    required this.icon,
    required this.title,
    required this.color,
  });
  final IconData icon;
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 31,
        height: 31,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
      const SizedBox(width: 9),
      Text(
        title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
      ),
    ],
  );
}

class _AirQualityCard extends StatelessWidget {
  const _AirQualityCard({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final category = data['category']?.toString();
    final advice = data['advice']?.toString();
    final disclaimer = data['disclaimer']?.toString();
    final apiColor = _parseColor(data['color']);
    final accent = apiColor ?? const Color(0xFF178B70);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE5F0EA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D183C2D),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.air_rounded, color: accent, size: 23),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Text(
                  'Indeks kualitas udara',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
              if (data['source'] != null)
                Text(
                  data['source'].toString(),
                  style: const TextStyle(color: Colors.black45, fontSize: 10),
                ),
            ],
          ),
          const SizedBox(height: 17),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _display(data['aqi_us']),
                style: TextStyle(
                  color: accent,
                  fontSize: 42,
                  height: 1,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.5,
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(left: 7, bottom: 5),
                child: Text(
                  'AQI AS',
                  style: TextStyle(
                    color: Colors.black45,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              if (category != null && category.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    category,
                    style: TextStyle(
                      color: accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Lokasi ${formatCoordinate(data['latitude'])}, ${formatCoordinate(data['longitude'])}',
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
          if (data['european_aqi'] != null) ...[
            const SizedBox(height: 4),
            Text(
              'Indeks Eropa ${data['european_aqi']} · skala yang dekat dengan AccuWeather',
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: _AirMetric(label: 'PM2.5', value: data['pm2_5']),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _AirMetric(label: 'PM10', value: data['pm10']),
              ),
            ],
          ),
          if (advice != null && advice.isNotEmpty) ...[
            const SizedBox(height: 13),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F8F4),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.tips_and_updates_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      advice,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: Color(0xFF34483E),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (disclaimer != null && disclaimer.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              disclaimer,
              style: const TextStyle(
                color: Colors.black45,
                fontSize: 10,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _display(dynamic value) =>
      value == null ? '—' : value.toString();

  static Color? _parseColor(dynamic value) {
    if (value is! String) return null;
    final hex = value.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
    return Color(int.parse('FF$hex', radix: 16));
  }
}

class _AirMetric extends StatelessWidget {
  const _AirMetric({required this.label, required this.value});

  final String label;
  final dynamic value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: BoxDecoration(
      color: const Color(0xFFF6F8F7),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Text(
          value == null ? '—' : value.toString(),
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
        ),
        const SizedBox(width: 3),
        const Text(
          'µg/m³',
          style: TextStyle(color: Colors.black45, fontSize: 9),
        ),
      ],
    ),
  );
}
