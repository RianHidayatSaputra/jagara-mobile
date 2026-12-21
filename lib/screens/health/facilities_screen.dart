import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../widgets/bottom_safe_body.dart';
import '../../widgets/empty_state.dart';
import 'facility_detail_screen.dart';

class FacilitiesScreen extends StatefulWidget {
  const FacilitiesScreen({super.key});

  @override
  State<FacilitiesScreen> createState() => _FacilitiesScreenState();
}

class _FacilitiesScreenState extends State<FacilitiesScreen> {
  final _api = ApiClient();
  List<dynamic> facilities = const [];
  int radius = 5000;
  String? type;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final response = await _api.get(
        '/faskes/nearby',
        query: {'radius_m': '$radius', 'type': ?type},
      );
      if (mounted) setState(() => facilities = ApiClient.listOf(response));
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      title: const Text('Faskes terdekat'),
    ),
    body: BottomSafeBody(
      child: RefreshIndicator(
        color: AppColors.forest,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            _hero(),
            const SizedBox(height: 18),
            const Text(
              'Atur pencarian',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: radius,
                    decoration: const InputDecoration(labelText: 'Radius'),
                    items: const [5000, 10000, 20000]
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text('${value ~/ 1000} km'),
                          ),
                        )
                        .toList(),
                    onChanged: loading
                        ? null
                        : (value) {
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
                    onChanged: loading
                        ? null
                        : (value) => setState(() => type = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: loading ? null : _load,
              icon: loading
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search_rounded),
              label: Text(loading ? 'Mencari faskes…' : 'Cari faskes'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF7166D8),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Hasil pencarian',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ),
                if (!loading && error == null)
                  Text(
                    '${facilities.length} lokasi',
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(22),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (error != null)
              _FacilitiesError(message: error!, onRetry: _load)
            else if (facilities.isEmpty)
              const EmptyState(
                icon: Icons.location_searching_rounded,
                title: 'Belum ada faskes ditemukan',
                text: 'Coba pilih radius atau jenis fasilitas yang berbeda.',
              )
            else
              ...facilities.whereType<Map<String, dynamic>>().map(
                (facility) => _FacilityCard(facility: facility),
              ),
            const SizedBox(height: 12),
            const _FacilitiesNote(),
          ],
        ),
      ),
    ),
  );

  Widget _hero() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF5149B8), Color(0xFF8378E6), Color(0xFFB3A5F5)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(23),
      boxShadow: const [
        BoxShadow(
          color: Color(0x23655BCB),
          blurRadius: 18,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: const Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BANTUAN DI SEKITAR',
                style: TextStyle(
                  color: Color(0xFFE8E5FF),
                  fontSize: 10,
                  letterSpacing: .7,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Temukan layanan\nkesehatan terdekat.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Pilih radius dan jenis fasilitas.',
                style: TextStyle(color: Color(0xFFF0EDFF), fontSize: 12),
              ),
            ],
          ),
        ),
        SizedBox(width: 10),
        Icon(Icons.local_hospital_rounded, color: Colors.white, size: 42),
      ],
    ),
  );
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({required this.facility});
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

class _FacilitiesError extends StatelessWidget {
  const _FacilitiesError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1EE),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        const Icon(Icons.location_off_rounded, color: Color(0xFFC65B45)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: Color(0xFF6A443D), fontSize: 12),
          ),
        ),
        IconButton(
          onPressed: onRetry,
          tooltip: 'Coba lagi',
          icon: const Icon(Icons.refresh_rounded, color: Color(0xFFC65B45)),
        ),
      ],
    ),
  );
}

class _FacilitiesNote extends StatelessWidget {
  const _FacilitiesNote();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F3F8),
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: Color(0xFF6673A7), size: 19),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Sumber data Kemenkes/SIRS. Jarak berupa garis lurus, bukan rute jalan. Ketersediaan IGD tidak realtime.',
            style: TextStyle(
              color: Color(0xFF505A7C),
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}
