import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../services/api_client.dart';
import '../../services/location_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/earthquake_area.dart';
import '../../utils/safety_status.dart';
import '../../widgets/bottom_safe_body.dart';
import '../safety/safety_confirmation_screen.dart';

class EarthquakeDetailScreen extends StatefulWidget {
  const EarthquakeDetailScreen({super.key, required this.event});
  final Map<String, dynamic> event;

  @override
  State<EarthquakeDetailScreen> createState() => _EarthquakeDetailScreenState();
}

class _EarthquakeDetailScreenState extends State<EarthquakeDetailScreen> {
  late Map<String, dynamic> _event = widget.event;
  Map<String, dynamic>? _location;
  String? _safetyStatus;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.event['id'];
    if (id != null) {
      try {
        final response = await ApiClient().get('/earthquakes/$id');
        if (!mounted) return;
        setState(() => _event = ApiClient.dataOf(response) ?? widget.event);
      } on ApiException catch (e) {
        if (mounted) setState(() => _error = e.message);
      } catch (_) {
        if (mounted) setState(() => _error = 'Detail gempa gagal dimuat.');
      }
    }
    try {
      final location = await LocationService.instance.latest();
      if (mounted) setState(() => _location = location);
    } on ApiException {
      // Confirmation stays hidden when the saved location cannot be loaded.
    }
    final eventId = _event['earthquake_event_id'] ?? _event['id'] ?? id;
    if (eventId != null) {
      try {
        final confirmation = await ApiClient().get(
          '/safety-confirmations',
          query: {'earthquake_event_id': '$eventId'},
        );
        if (mounted) {
          setState(() {
            _safetyStatus = ApiClient.dataOf(
              confirmation,
            )?['status']?.toString();
          });
        }
      } on ApiException {
        // The confirmation button stays available if the status cannot be loaded.
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openConfirmation() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SafetyConfirmationScreen(event: _event),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final region = _event['region']?.toString() ?? 'Informasi gempa';
    final magnitude = _event['magnitude'];
    final depth = _event['depth_km'] ?? _event['depth'];
    final date = (_event['datetime'] ?? _event['occurred_at'])?.toString();
    final point = _coordinates(_event);
    final shakemap = _event['shakemap']?.toString();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Detail gempa',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: BottomSafeBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            if (_loading) ...[
              const LinearProgressIndicator(minHeight: 3),
              const SizedBox(height: 12),
            ],
            if (_error != null) ...[
              _InlineMessage(text: 'Detail terbaru tidak tersedia: $_error'),
              const SizedBox(height: 12),
            ],
            _Entrance(
              child: _EarthquakeHero(
                region: region,
                magnitude: magnitude,
                date: date,
              ),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: _MetricCard(
                    icon: Icons.south_rounded,
                    label: 'Kedalaman',
                    value: depth == null ? '—' : '$depth km',
                    color: const Color(0xFF4D79D8),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricCard(
                    icon: Icons.my_location_rounded,
                    label: 'Koordinat',
                    value: point == null
                        ? 'Tidak tersedia'
                        : '${point.latitude.toStringAsFixed(3)}, ${point.longitude.toStringAsFixed(3)}',
                    color: const Color(0xFF8B68D6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const _SectionHeading(
              icon: Icons.map_outlined,
              title: 'Lokasi gempa',
            ),
            const SizedBox(height: 9),
            if (point == null)
              const _MapUnavailable()
            else
              _EarthquakeMap(point: point, region: region),
            if (_event['potency'] != null || _event['attribution'] != null) ...[
              const SizedBox(height: 19),
              const _SectionHeading(
                icon: Icons.info_outline_rounded,
                title: 'Informasi tambahan',
              ),
              const SizedBox(height: 9),
              _ExtraInfoCard(event: _event),
            ],
            if (shakemap != null &&
                shakemap.isNotEmpty &&
                shakemap.startsWith('http')) ...[
              const SizedBox(height: 19),
              const _SectionHeading(
                icon: Icons.image_search_rounded,
                title: 'Shakemap',
              ),
              const SizedBox(height: 9),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.network(
                  shakemap,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : Container(
                          height: 220,
                          color: const Color(0xFFE9F0EC),
                          alignment: Alignment.center,
                          child: const CircularProgressIndicator(),
                        ),
                  errorBuilder: (_, _, _) => const _ShakemapUnavailable(),
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Sumber data: BMKG / InaTEWS',
              style: TextStyle(color: Colors.black45, fontSize: 11),
            ),
          ],
        ),
      ),
      bottomNavigationBar:
          isEarthquakeInUserArea(_event, _location) &&
              !isSafetyChoiceLocked(_safetyStatus)
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(18, 10, 18, 14),
              child: FilledButton.icon(
                onPressed: _openConfirmation,
                icon: const Icon(Icons.shield_rounded),
                label: const Text('Konfirmasi AMAN / BUTUH BANTUAN'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.forest,
                  minimumSize: const Size.fromHeight(53),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  static LatLng? _coordinates(Map<String, dynamic> event) {
    final latitude = _number(event['latitude'] ?? event['lat']);
    final longitude = _number(
      event['longitude'] ?? event['lng'] ?? event['lon'],
    );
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
}

class _EarthquakeHero extends StatelessWidget {
  const _EarthquakeHero({
    required this.region,
    required this.magnitude,
    required this.date,
  });

  final String region;
  final dynamic magnitude;
  final String? date;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFEE7958), Color(0xFFE94F72), Color(0xFF9A62C8)],
      ),
      borderRadius: BorderRadius.circular(26),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFFE65C68).withValues(alpha: .2),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'EVENT GEMPA',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                region,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 19,
                  height: 1.2,
                ),
              ),
              if (date != null && date!.isNotEmpty) ...[
                const SizedBox(height: 7),
                Text(
                  date!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .86),
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: .7, end: 1),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .19),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .35)),
            ),
            child: Center(
              child: Text(
                magnitude?.toString() ?? '—',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 88),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.black54, fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppColors.forest, size: 19),
      const SizedBox(width: 7),
      Text(
        title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
      ),
    ],
  );
}

class _EarthquakeMap extends StatelessWidget {
  const _EarthquakeMap({required this.point, required this.region});
  final LatLng point;
  final String region;

  @override
  Widget build(BuildContext context) => Container(
    height: 270,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.border),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF173D31).withValues(alpha: .05),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(21),
      child: Stack(
        children: [
          FlutterMap(
            options: MapOptions(initialCenter: point, initialZoom: 6.5),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.jagara',
                maxZoom: 19,
              ),
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: point,
                    radius: 34,
                    useRadiusInMeter: false,
                    color: const Color(0xFFE84F68).withValues(alpha: .2),
                    borderColor: const Color(0xFFE84F68).withValues(alpha: .45),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: point,
                    width: 54,
                    height: 58,
                    child: Tooltip(
                      message: region,
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFFE84F68),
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
          Positioned(
            left: 10,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(13),
                boxShadow: const [
                  BoxShadow(color: Color(0x18000000), blurRadius: 8),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.place_rounded, size: 15, color: Color(0xFFE84F68)),
                  SizedBox(width: 5),
                  Text(
                    'Titik gempa',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ExtraInfoCard extends StatelessWidget {
  const _ExtraInfoCard({required this.event});
  final Map<String, dynamic> event;

  @override
  Widget build(BuildContext context) {
    final details = <(String, String, IconData)>[];
    if (event['potency'] != null) {
      details.add(('Potensi', event['potency'].toString(), Icons.bolt_rounded));
    }
    if (event['attribution'] != null) {
      details.add((
        'Atribusi',
        event['attribution'].toString(),
        Icons.source_outlined,
      ));
    }
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var index = 0; index < details.length; index++) ...[
            if (index > 0) const Divider(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(details[index].$3, size: 19, color: AppColors.forest),
                const SizedBox(width: 10),
                SizedBox(
                  width: 76,
                  child: Text(
                    details[index].$1,
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: Text(
                    details[index].$2,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MapUnavailable extends StatelessWidget {
  const _MapUnavailable();

  @override
  Widget build(BuildContext context) => Container(
    height: 190,
    alignment: Alignment.center,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.location_off_rounded, color: Color(0xFF89968F), size: 32),
        SizedBox(height: 8),
        Text(
          'Koordinat lokasi gempa tidak tersedia dari API.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54),
        ),
      ],
    ),
  );
}

class _ShakemapUnavailable extends StatelessWidget {
  const _ShakemapUnavailable();

  @override
  Widget build(BuildContext context) => Container(
    height: 190,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFFE9F0EC),
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Text(
      'Shakemap tidak dapat dimuat.',
      style: TextStyle(color: Colors.black54),
    ),
  );
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1E8),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.info_outline_rounded,
          color: Color(0xFFC76943),
          size: 19,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Color(0xFF9D5138), fontSize: 12),
          ),
        ),
      ],
    ),
  );
}

class _Entrance extends StatelessWidget {
  const _Entrance({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 420),
    curve: Curves.easeOutCubic,
    builder: (context, progress, child) => Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, 18 * (1 - progress)),
        child: child,
      ),
    ),
    child: child,
  );
}
