import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import 'demo_earthquake_screen.dart';
import 'earthquake_detail_screen.dart';

class EarthquakeHistoryScreen extends StatefulWidget {
  const EarthquakeHistoryScreen({super.key});

  @override
  State<EarthquakeHistoryScreen> createState() =>
      _EarthquakeHistoryScreenState();
}

class _EarthquakeHistoryScreenState extends State<EarthquakeHistoryScreen> {
  final ApiClient _api = ApiClient();
  List<dynamic> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final result = await _api.get(
        '/earthquakes',
        query: const {'page': '1', 'per_page': '30'},
      );
      if (mounted) setState(() => _items = ApiClient.listOf(result));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Riwayat gempa gagal dimuat.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openEvent(Map<String, dynamic> event) {
    if (event['id'] == null) {
      showNotice(context, 'ID gempa tidak tersedia dari API.');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EarthquakeDetailScreen(event: event)),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      title: const Text(
        'Riwayat gempa',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      actions: [
        IconButton(
          tooltip: 'Segarkan',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
        IconButton(
          tooltip: 'Mode demo',
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DemoEarthquakeScreen()),
          ),
          icon: const Icon(Icons.science_outlined),
        ),
      ],
    ),
    body: RefreshIndicator(
      color: AppColors.forest,
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
        itemCount: _loading
            ? 2
            : _error != null
            ? 2
            : _items.isEmpty
            ? 2
            : _items.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return _header();
          if (_loading) return _loadingCard(index);
          if (_error != null) return _errorCard();
          if (_items.isEmpty) return _emptyCard();
          final item = _items[index - 1];
          if (item is! Map<String, dynamic>) return const SizedBox.shrink();
          return _AnimatedEventCard(
            key: ValueKey(item['id'] ?? index),
            index: index - 1,
            event: item,
            onTap: () => _openEvent(item),
          );
        },
      ),
    ),
  );

  Widget _header() => Container(
    margin: const EdgeInsets.only(bottom: 18),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF08785E), Color(0xFF24A984), Color(0xFF7BD9B3)],
      ),
      borderRadius: BorderRadius.circular(25),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF08785E).withValues(alpha: .19),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .17),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'PANTAU AKTIVITAS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Info gempa\nterkini dan terdahulu',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 21,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Data BMKG / InaTEWS dari API JAGARA',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .88),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: .78, end: 1),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) => Transform.scale(
            scale: scale,
            child: child,
          ),
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .17),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .32)),
            ),
            child: const Icon(
              Icons.vibration_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _loadingCard(int index) => Container(
    height: index == 1 ? 110 : 132,
    margin: const EdgeInsets.only(bottom: 11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Center(
      child: index == 1
          ? const SizedBox.square(
              dimension: 25,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : const Text('Memuat data gempa…', style: TextStyle(color: Colors.black54)),
    ),
  );

  Widget _errorCard() => _StateCard(
    icon: Icons.cloud_off_rounded,
    color: const Color(0xFFE56C4D),
    title: 'Data belum tersedia',
    message: _error ?? 'Riwayat gempa gagal dimuat.',
    actionLabel: 'Coba lagi',
    onPressed: _load,
  );

  Widget _emptyCard() => const _StateCard(
    icon: Icons.travel_explore_rounded,
    color: Color(0xFF4B9C7A),
    title: 'Belum ada riwayat',
    message: 'Belum ada data gempa yang tersedia saat ini.',
  );
}

class _AnimatedEventCard extends StatelessWidget {
  const _AnimatedEventCard({
    super.key,
    required this.index,
    required this.event,
    required this.onTap,
  });

  final int index;
  final Map<String, dynamic> event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final magnitude = event['magnitude'];
    final value = magnitude is num
        ? magnitude.toDouble()
        : double.tryParse(magnitude?.toString() ?? '');
    final accent = value == null
        ? const Color(0xFF637BFF)
        : value >= 6
        ? const Color(0xFFE45F55)
        : value >= 4
        ? const Color(0xFFE89A42)
        : const Color(0xFF4A9A7D);
    final region = event['region']?.toString() ?? 'Wilayah tidak diketahui';
    final date = (event['datetime'] ?? event['occurred_at'])?.toString();
    final depth = event['depth'];

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(
        milliseconds: 360 + (index.clamp(0, 5).toInt() * 65),
      ),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - progress)),
          child: child,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 11),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(21),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1A5541).withValues(alpha: .045),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(21),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(21),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  Container(
                    width: 62,
                    height: 66,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .11),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.vibration_rounded, color: accent, size: 20),
                        const SizedBox(height: 2),
                        Text(
                          value == null ? '—' : value.toStringAsFixed(1),
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          region,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 8,
                          runSpacing: 5,
                          children: [
                            if (depth != null)
                              _InfoPill(
                                icon: Icons.south_rounded,
                                text: '${depth} km',
                              ),
                            if (date != null && date.isNotEmpty)
                              _InfoPill(
                                icon: Icons.schedule_rounded,
                                text: date,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 15,
                    color: Color(0xFF93A29B),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 220),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: const Color(0xFF81928A)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF718078)),
          ),
        ),
      ],
    ),
  );
}

class _StateCard extends StatelessWidget {
  const _StateCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onPressed,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(23),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .11),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(height: 12),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black54, height: 1.4),
        ),
        if (actionLabel != null && onPressed != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(actionLabel!),
          ),
        ],
      ],
    ),
  );
}
