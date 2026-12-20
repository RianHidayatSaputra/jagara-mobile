import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/location_service.dart';
import '../../theme/app_colors.dart';
import '../activity/activity_screen.dart';
import '../account/emergency_contacts_screen.dart';
import '../community/community_screen.dart';
import '../earthquake/earthquake_detail_screen.dart';
import '../earthquake/earthquake_history_screen.dart';
import '../health/health_screen.dart';
import '../health/facilities_screen.dart';
import '../monitor/monitor_screen.dart';
import '../safety/safety_confirmation_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onOpenHealth});
  final VoidCallback? onOpenHealth;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = ApiClient();
  Map<String, dynamic>? earthquake;
  Map<String, dynamic>? air;
  Map<String, dynamic>? pending;
  Map<String, dynamic>? location;
  List<dynamic> contacts = const [];
  bool contactsLoaded = false;
  String? earthquakeError;
  String? airError;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      earthquakeError = null;
      airError = null;
    });
    try {
      await LocationService.instance.updateServer();
    } on LocationServiceException {
      // Location permission can be granted later in the device settings.
    } on ApiException {
      // The API can still use the last saved location.
    }
    final results = await Future.wait<Object>([
      _api
          .get('/earthquakes/latest')
          .then<Object>((value) => value)
          .catchError((Object e) => e),
      _api
          .get('/air-quality')
          .then<Object>((value) => value)
          .catchError((Object e) => e),
      _api
          .get('/check-ins/pending')
          .then<Object>((value) => value)
          .catchError((Object e) => e),
      LocationService.instance
          .latest()
          .then<Object>((value) => value ?? <String, dynamic>{})
          .catchError((Object e) => e),
      _api
          .get('/emergency-contacts')
          .then<Object>((value) => value)
          .catchError((Object e) => e),
    ]);
    if (!mounted) return;
    setState(() {
      if (results[0] is Map<String, dynamic>) {
        earthquake = ApiClient.dataOf(results[0] as Map<String, dynamic>);
      } else {
        earthquakeError = results[0].toString();
      }
      if (results[1] is Map<String, dynamic>) {
        air = ApiClient.dataOf(results[1] as Map<String, dynamic>);
      } else {
        airError = results[1].toString();
      }
      if (results[2] is Map<String, dynamic>) {
        pending = ApiClient.dataOf(results[2] as Map<String, dynamic>);
      }
      if (results[3] is Map<String, dynamic>) {
        location = results[3] as Map<String, dynamic>;
      }
      if (results[4] is Map<String, dynamic>) {
        contacts = ApiClient.listOf(results[4] as Map<String, dynamic>);
        contactsLoaded = true;
      }
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: AppColors.forest,
    onRefresh: _load,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
      children: [
        _buildHeader(),
        const SizedBox(height: 20),
        _Entrance(child: _HeroCard(onTap: _openEarthquakeHistory)),
        const SizedBox(height: 22),
        _SectionHeading(
          title: 'Ringkasan hari ini',
          actionLabel: 'Perbarui',
          onTap: _load,
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                icon: Icons.public_rounded,
                label: 'Gempa relevan',
                value: earthquake == null
                    ? '—'
                    : 'M${earthquake!['magnitude'] ?? '—'}',
                detail: earthquake == null
                    ? 'Belum ada event'
                    : (earthquake!['region'] ?? 'Wilayah').toString(),
                tint: const Color(0xFFFFF0E7),
                accent: const Color(0xFFE77C3C),
                onTap: _openEarthquakeHistory,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: _SummaryCard(
                icon: Icons.air_rounded,
                label: 'Kualitas udara',
                value: air?['aqi_us']?.toString() ?? '—',
                detail: air?['category']?.toString() ?? 'Menunggu lokasi',
                tint: const Color(0xFFE8F7EE),
                accent: AppColors.forest,
                onTap: _showHealth,
              ),
            ),
          ],
        ),
        if (loading && earthquake == null && air == null)
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: LinearProgressIndicator(minHeight: 3),
          ),
        if (earthquakeError != null)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: _InlineError(message: earthquakeError!, onRetry: _load),
          ),
        if (airError != null)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: _InlineError(message: airError!, onRetry: _load),
          ),
        const SizedBox(height: 23),
        _SectionHeading(
          title: 'Siaga',
          actionLabel: 'Lihat gempa',
          onTap: _openEarthquakeHistory,
        ),
        const SizedBox(height: 11),
        if (earthquake == null)
          const _EmptyFeatureCard(
            icon: Icons.shield_moon_rounded,
            title: 'Tidak ada gempa relevan',
            message:
                'Beranda akan menampilkan peringatan yang cocok dengan lokasi tersimpan Anda.',
            tint: Color(0xFFF0F2FA),
            accent: Color(0xFF6673A7),
          )
        else
          _EarthquakeCard(
            event: earthquake!,
            onTap: () => _open(EarthquakeDetailScreen(event: earthquake!)),
          ),
        if (earthquake != null)
          Padding(
            padding: const EdgeInsets.only(top: 9),
            child: OutlinedButton.icon(
              onPressed: () =>
                  _open(SafetyConfirmationScreen(event: earthquake!)),
              icon: const Icon(Icons.verified_user_outlined),
              label: const Text('Konfirmasi kondisi saya'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: AppColors.forest,
                side: const BorderSide(color: Color(0xFFCFE4D9)),
              ),
            ),
          ),
        if (pending != null) ...[
          const SizedBox(height: 11),
          _PendingCheckInCard(
            onTap: () => _open(const MonitorScreen()),
            question:
                (pending!['question'] ?? 'Apakah kondisi Anda baik hari ini?')
                    .toString(),
          ),
        ],
        if (contactsLoaded && contacts.isEmpty) ...[
          const SizedBox(height: 10),
          _ContactPrompt(onTap: () => _open(const EmergencyContactsScreen())),
        ],
        const SizedBox(height: 24),
        const _SectionHeading(title: 'Jelajahi JAGARA'),
        const SizedBox(height: 11),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.directions_run_rounded,
                title: 'Gerak',
                subtitle: 'Lari & jalan',
                gradient: const [Color(0xFF706BEB), Color(0xFF9A8DF7)],
                onTap: () => _open(const ActivityScreen()),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAction(
                icon: Icons.groups_rounded,
                title: 'Komunitas',
                subtitle: 'Jaga warga',
                gradient: const [Color(0xFFEF9861), Color(0xFFFFBD7C)],
                onTap: () => _open(const CommunityScreen()),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAction(
                icon: Icons.local_hospital_rounded,
                title: 'Faskes',
                subtitle: 'Terdekat',
                gradient: const [Color(0xFF36A89A), Color(0xFF72D4B1)],
                onTap: () => _open(const FacilitiesScreen()),
              ),
            ),
          ],
        ),
        if (location != null) ...[
          const SizedBox(height: 17),
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 16,
                color: AppColors.forest,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Lokasi terakhir tersimpan • ${location!['recorded_at'] ?? location!['created_at'] ?? ''}',
                  style: const TextStyle(color: Colors.black54, fontSize: 11),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        const Center(
          child: Text(
            'Gempa: BMKG / InaTEWS  •  Udara: Open-Meteo',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black45, fontSize: 11),
          ),
        ),
      ],
    ),
  );

  Widget _buildHeader() => Row(
    children: [
      Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF075B46), Color(0xFF24A878)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(17),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26075B46),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: const Icon(
          Icons.health_and_safety_rounded,
          color: Colors.white,
          size: 25,
        ),
      ),
      const SizedBox(width: 12),
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'JAGARA',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 19,
                letterSpacing: 1.2,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Jaga raga. Jaga warga.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
        ),
      ),
      Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: 'Segarkan data',
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded, color: AppColors.forest),
        ),
      ),
    ],
  );

  void _openEarthquakeHistory() => _open(const EarthquakeHistoryScreen());
  void _showHealth() {
    final onOpenHealth = widget.onOpenHealth;
    if (onOpenHealth != null) {
      onOpenHealth();
    } else {
      _open(const HealthScreen());
    }
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
}

class _HeroCard extends StatefulWidget {
  const _HeroCard({required this.onTap});
  final VoidCallback onTap;
  @override
  State<_HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<_HeroCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF064B3C), Color(0xFF087E5C), Color(0xFF27B77D)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(27),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33065B45),
          blurRadius: 24,
          offset: Offset(0, 12),
        ),
      ],
    ),
    child: Stack(
      children: [
        Positioned(
          right: -47,
          top: -63,
          child: Container(
            width: 190,
            height: 190,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          ),
        ),
        Positioned(
          right: 33,
          bottom: -84,
          child: Container(
            width: 164,
            height: 164,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFB9FFDA).withValues(alpha: 0.12),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(21, 20, 21, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xFFC5FFE0),
                          size: 14,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'SIAP SIAGA BERSAMA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(0, -4 * _controller.value),
                      child: child,
                    ),
                    child: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Icon(
                        Icons.shield_rounded,
                        color: Color(0xFFD5FFE9),
                        size: 28,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Jaga raga.\nSiap saat darurat.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  height: 1.12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: 9),
              const Text(
                'Pantau kondisi, keselamatan, dan aktivitas Anda dalam satu tempat.',
                style: TextStyle(
                  color: Color(0xFFD7F5E5),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 17),
              FilledButton.icon(
                onPressed: widget.onTap,
                icon: const Icon(Icons.public_rounded, size: 18),
                label: const Text('Pantau informasi gempa'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.forest,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 12,
                  ),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.actionLabel, this.onTap});
  final String title;
  final String? actionLabel;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: -.25,
        ),
      ),
      if (actionLabel != null)
        TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.forest,
            visualDensity: VisualDensity.compact,
          ),
          child: Text(
            actionLabel!,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
    ],
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.tint,
    required this.accent,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final Color tint;
  final Color accent;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => _Entrance(
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(21),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(21),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: const Color(0xFFEAF0EC)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 19),
              ),
              const SizedBox(height: 11),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: accent,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.black54, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _EarthquakeCard extends StatelessWidget {
  const _EarthquakeCard({required this.event, required this.onTap});
  final Map<String, dynamic> event;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => _Entrance(
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFF0E7DF)),
          ),
          child: Row(
            children: [
              Container(
                width: 47,
                height: 47,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFE5CF), Color(0xFFFFF4E8)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.vibration_rounded,
                  color: Color(0xFFE77C3C),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Magnitudo ${event['magnitude'] ?? '—'}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      (event['region'] ?? 'Wilayah tidak diketahui').toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      (event['datetime'] ?? event['occurred_at'] ?? '')
                          .toString(),
                      style: const TextStyle(
                        color: Colors.black45,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 15,
                color: Color(0xFF8A9991),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PendingCheckInCard extends StatelessWidget {
  const _PendingCheckInCard({required this.onTap, required this.question});
  final VoidCallback onTap;
  final String question;
  @override
  Widget build(BuildContext context) => _Entrance(
    child: Material(
      color: const Color(0xFFEAF8F0),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.favorite_rounded,
                  color: AppColors.forest,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Check-in harian',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      question,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.forest),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ContactPrompt extends StatelessWidget {
  const _ContactPrompt({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFFFF1EE),
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(
              Icons.contact_emergency_rounded,
              color: Color(0xFFD86550),
            ),
            const SizedBox(width: 11),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tambahkan kontak darurat',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Siapkan orang yang dapat dihubungi saat Anda butuh bantuan.',
                    style: TextStyle(color: Colors.black54, fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFD86550)),
          ],
        ),
      ),
    ),
  );
}

class _EmptyFeatureCard extends StatelessWidget {
  const _EmptyFeatureCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.tint,
    required this.accent,
  });
  final IconData icon;
  final String title;
  final String message;
  final Color tint;
  final Color accent;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        Icon(icon, color: accent),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                message,
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> gradient;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => _Entrance(
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.fromLTRB(11, 13, 9, 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: gradient.first.withValues(alpha: .2),
                blurRadius: 13,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(height: 13),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF0F0),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF9F3939), fontSize: 11),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: onRetry,
          icon: const Icon(
            Icons.refresh_rounded,
            size: 18,
            color: Color(0xFF9F3939),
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
    duration: const Duration(milliseconds: 520),
    curve: Curves.easeOutCubic,
    tween: Tween(begin: 0, end: 1),
    builder: (context, value, child) => Opacity(
      opacity: value,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - value)),
        child: child,
      ),
    ),
    child: child,
  );
}
