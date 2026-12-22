import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../services/api_client.dart';
import '../../services/location_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/activity_distance.dart';
import '../../utils/notice.dart';
import '../../widgets/bottom_safe_body.dart';

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  final ApiClient _api = ApiClient();
  StreamSubscription<Position>? _positions;
  Timer? _clock;
  DateTime? _startedAt;
  DateTime? _endedAt;
  ActivityDistanceTracker? _tracker;
  Duration _elapsed = Duration.zero;
  double _distanceM = 0;
  String _activityType = 'run';
  bool _running = false;
  bool _sharing = false;
  bool _saving = false;
  bool _loadingSummary = false;
  bool _loadingHistory = false;
  bool _historyRequested = false;
  Map<String, dynamic>? _summary;
  List<dynamic> _history = const [];
  String? _summaryError;
  String? _historyError;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _positions?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    if (_loadingSummary) return;
    setState(() {
      _loadingSummary = true;
      _summaryError = null;
    });
    try {
      final response = await _api.get('/activities/summary');
      if (!mounted) return;
      setState(() => _summary = ApiClient.dataOf(response));
    } on ApiException catch (e) {
      if (mounted) setState(() => _summaryError = e.message);
    } catch (_) {
      if (mounted) setState(() => _summaryError = 'Ringkasan gagal dimuat.');
    } finally {
      if (mounted) setState(() => _loadingSummary = false);
    }
  }

  Future<void> _loadHistory() async {
    if (_loadingHistory) return;
    setState(() {
      _loadingHistory = true;
      _historyError = null;
      _historyRequested = true;
    });
    try {
      final response = await _api.get('/activities');
      if (!mounted) return;
      setState(() => _history = ApiClient.listOf(response));
    } on ApiException catch (e) {
      if (mounted) setState(() => _historyError = e.message);
    } catch (_) {
      if (mounted) setState(() => _historyError = 'Riwayat gagal dimuat.');
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  Future<void> _refresh() async {
    await _loadSummary();
    if (_historyRequested) await _loadHistory();
  }

  Future<void> _start() async {
    try {
      await LocationService.instance.currentPosition();
      if (!mounted) return;
      final startedAt = DateTime.now();
      _startedAt = startedAt;
      _endedAt = null;
      _tracker = ActivityDistanceTracker(
        maxSpeedMps: ActivityDistanceTracker.maxSpeedFor(_activityType),
        distanceBetween: Geolocator.distanceBetween,
      );
      _distanceM = 0;
      _elapsed = Duration.zero;
      final settings = defaultTargetPlatform == TargetPlatform.android
          ? AndroidSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              distanceFilter: 0,
              intervalDuration: const Duration(seconds: 1),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 0,
            );
      _positions = Geolocator.getPositionStream(locationSettings: settings)
          .listen(
            (position) {
              final tracker = _tracker;
              if (tracker == null) return;
              tracker.add(
                latitude: position.latitude,
                longitude: position.longitude,
                accuracyM: position.accuracy,
                recordedAt: position.timestamp,
                speedMps: position.speed,
                speedAccuracyMps: position.speedAccuracy,
              );
              _distanceM = tracker.distanceM;
              if (mounted) setState(() {});
            },
            onError: (Object error) {
              if (mounted) {
                showNotice(context, 'Lokasi aktivitas terhenti: $error');
              }
            },
          );
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _startedAt != null) {
          setState(() => _elapsed = DateTime.now().difference(_startedAt!));
        }
      });
      setState(() => _running = true);
    } on LocationServiceException catch (e) {
      if (mounted) showNotice(context, e.message);
    } catch (_) {
      if (mounted) showNotice(context, 'GPS tidak dapat dimulai.');
    }
  }

  Future<void> _stopAndSave() async {
    final startedAt = _startedAt;
    if (startedAt == null || _saving) return;
    _endedAt = DateTime.now();
    await _positions?.cancel();
    _positions = null;
    _clock?.cancel();
    _clock = null;
    _tracker = null;
    if (!mounted) return;
    setState(() {
      _running = false;
      _saving = true;
    });
    try {
      await _api.post('/activities', {
        'type': _activityType,
        'distance_m': _distanceM.round(),
        'duration_seconds': _endedAt!.difference(startedAt).inSeconds,
        'started_at': startedAt.toUtc().toIso8601String(),
        'ended_at': _endedAt!.toUtc().toIso8601String(),
      }, authenticated: true);
      if (!mounted) return;
      showNotice(context, 'Aktivitas tersimpan.');
      setState(() {
        _distanceM = 0;
        _elapsed = Duration.zero;
        _startedAt = null;
      });
      await _refresh();
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } catch (_) {
      if (mounted) showNotice(context, 'Aktivitas gagal disimpan.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setSharing(bool value) async {
    setState(() => _sharing = value);
    try {
      await _api.put('/activities/share-settings', {'enabled': value});
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _sharing = !value);
      showNotice(context, e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _sharing = !value);
      showNotice(context, 'Pengaturan berbagi gagal disimpan.');
    }
  }

  String _distanceText(double meters) => meters < 1000
      ? '${meters.round()} m'
      : '${(meters / 1000).toStringAsFixed(2)} km';

  String _clockText(Duration value) =>
      '${value.inHours.toString().padLeft(2, '0')}:${(value.inMinutes % 60).toString().padLeft(2, '0')}:${(value.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      title: const Text('Gerak', style: TextStyle(fontWeight: FontWeight.w900)),
      actions: [
        IconButton(
          tooltip: 'Muat ringkasan dan riwayat',
          onPressed: _loadingSummary || _loadingHistory ? null : _refresh,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: BottomSafeBody(
      child: RefreshIndicator(
        color: AppColors.forest,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
          children: [
            _summaryCard(),
            const SizedBox(height: 16),
            _trackerCard(),
            const SizedBox(height: 12),
            _sharingTile(),
            const SizedBox(height: 21),
            _historySection(),
          ],
        ),
      ),
    ),
  );

  Widget _summaryCard() {
    final data = _summary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F6F0),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  color: AppColors.forest,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ringkasan aktivitas',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Rekap dari akun Anda',
                      style: TextStyle(color: Colors.black54, fontSize: 11),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _loadingSummary ? null : _loadSummary,
                icon: _loadingSummary
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 16),
                label: Text(data == null ? 'Muat' : 'Perbarui'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_summaryError != null)
            _InlineHint(
              icon: Icons.cloud_off_rounded,
              color: const Color(0xFFD36B50),
              text: _summaryError!,
            )
          else if (data == null || data.isEmpty)
            const _InlineHint(
              icon: Icons.bar_chart_rounded,
              color: Color(0xFF6A7C73),
              text: 'Ringkasan dimuat saat Anda menekan tombol Muat.',
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: data.entries
                  .take(4)
                  .map(
                    (entry) => _SummaryValue(
                      label: _labelFor(entry.key),
                      value: entry.value.toString(),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  String _labelFor(String key) => key
      .replaceAll('_', ' ')
      .split(' ')
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');

  Widget _trackerCard() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF075B46), Color(0xFF13856A), Color(0xFF42B98A)],
      ),
      borderRadius: BorderRadius.circular(25),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF075B46).withValues(alpha: .18),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(
                _activityType == 'run'
                    ? Icons.directions_run_rounded
                    : Icons.directions_walk_rounded,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _running ? 'Sesi sedang berlangsung' : 'Siap bergerak?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _running
                        ? 'GPS aktif merekam sesi'
                        : 'Pilih aktivitas lalu mulai sesi',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .82),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (_running) const _LiveBadge(),
          ],
        ),
        const SizedBox(height: 17),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: Colors.white.withValues(alpha: .16)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _TrackerMetric(
                  label: 'DURASI',
                  value: _clockText(_elapsed),
                  icon: Icons.timer_outlined,
                ),
              ),
              Container(
                width: 1,
                height: 42,
                color: Colors.white.withValues(alpha: .25),
              ),
              Expanded(
                child: _TrackerMetric(
                  label: 'JARAK',
                  value: _distanceText(_distanceM),
                  icon: Icons.route_rounded,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            const Text(
              'Aktivitas',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Wrap(
                spacing: 7,
                children: [
                  _ActivityChoice(
                    label: 'Lari',
                    icon: Icons.directions_run_rounded,
                    selected: _activityType == 'run',
                    enabled: !_running,
                    onTap: () => setState(() => _activityType = 'run'),
                  ),
                  _ActivityChoice(
                    label: 'Jalan',
                    icon: Icons.directions_walk_rounded,
                    selected: _activityType == 'walk',
                    enabled: !_running,
                    onTap: () => setState(() => _activityType = 'walk'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _saving ? null : (_running ? _stopAndSave : _start),
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.forest,
                    ),
                  )
                : Icon(
                    _running ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  ),
            label: Text(
              _saving
                  ? 'Menyimpan aktivitas…'
                  : _running
                  ? 'Selesai dan simpan'
                  : 'Mulai sesi',
            ),
            style: FilledButton.styleFrom(
              foregroundColor: _running
                  ? const Color(0xFFD63E4D)
                  : AppColors.forest,
              backgroundColor: Colors.white,
              minimumSize: const Size.fromHeight(49),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _sharingTile() => Container(
    padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFECEAFF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.groups_rounded, color: Color(0xFF6E62CE)),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Berbagi dengan family',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
              ),
              SizedBox(height: 3),
              Text(
                'Izinkan family melihat total aktivitas.',
                style: TextStyle(color: Colors.black54, fontSize: 11),
              ),
            ],
          ),
        ),
        Switch(value: _sharing, onChanged: _setSharing),
      ],
    ),
  );

  Widget _historySection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'Riwayat aktivitas',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
          if (_historyRequested && !_loadingHistory && _historyError == null)
            Text(
              '${_history.length} sesi',
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
          const SizedBox(width: 4),
          TextButton.icon(
            onPressed: _loadingHistory ? null : _loadHistory,
            icon: _loadingHistory
                ? const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    _historyRequested
                        ? Icons.refresh_rounded
                        : Icons.history_rounded,
                  ),
            label: Text(_historyRequested ? 'Muat ulang' : 'Lihat'),
          ),
        ],
      ),
      const SizedBox(height: 4),
      if (_loadingHistory)
        const _InlineHint(
          icon: Icons.sync_rounded,
          color: AppColors.forest,
          text: 'Mengambil riwayat aktivitas…',
        )
      else if (_historyError != null)
        _InlineHint(
          icon: Icons.cloud_off_rounded,
          color: const Color(0xFFD36B50),
          text: _historyError!,
        )
      else if (!_historyRequested)
        const _InlineHint(
          icon: Icons.history_rounded,
          color: Color(0xFF6A7C73),
          text: 'Riwayat dimuat saat Anda menekan Lihat.',
        )
      else if (_history.isEmpty)
        const _InlineHint(
          icon: Icons.directions_walk_rounded,
          color: Color(0xFF6A7C73),
          text: 'Belum ada aktivitas yang tersimpan.',
        )
      else ...[
        for (final item in _history.take(20))
          if (item is Map<String, dynamic>) _ActivityHistoryCard(item: item),
        if (_history.length > 20)
          const _InlineHint(
            icon: Icons.info_outline_rounded,
            color: Color(0xFF6A7C73),
            text: 'Menampilkan 20 sesi terbaru dari riwayat yang tersedia.',
          ),
      ],
    ],
  );
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 112),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF7F1),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.black54, fontSize: 10),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.ink,
            fontWeight: FontWeight.w900,
            fontSize: 14,
          ),
        ),
      ],
    ),
  );
}

class _ActivityHistoryCard extends StatelessWidget {
  const _ActivityHistoryCard({required this.item});
  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final type = item['type']?.toString();
    final isRun = type == 'run';
    final accent = isRun ? const Color(0xFF7068D5) : const Color(0xFF2497A2);
    final distance = item['distance_m'];
    final distanceText = distance is num
        ? distance < 1000
              ? '${distance.round()} m'
              : '${(distance / 1000).toStringAsFixed(2)} km'
        : 'Jarak tidak tersedia';
    final seconds = item['duration_seconds'];
    final durationText = seconds is num ? '${seconds ~/ 60} menit' : null;
    final date = (item['started_at'] ?? item['created_at'])?.toString();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - progress)),
          child: child,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .11),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                isRun
                    ? Icons.directions_run_rounded
                    : Icons.directions_walk_rounded,
                color: accent,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isRun
                        ? 'Lari'
                        : type == 'walk'
                        ? 'Jalan'
                        : 'Aktivitas',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      distanceText,
                      if (durationText != null) durationText,
                    ].join(' · '),
                    style: const TextStyle(color: Colors.black54, fontSize: 11),
                  ),
                  if (date != null && date.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      date,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.black45,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: accent),
          ],
        ),
      ),
    );
  }
}

class _TrackerMetric extends StatelessWidget {
  const _TrackerMetric({
    required this.label,
    required this.value,
    required this.icon,
  });
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 9),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xFFD0F4E3), size: 14),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFFD0F4E3),
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: .8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ActivityChoice extends StatelessWidget {
  const _ActivityChoice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    decoration: BoxDecoration(
      color: selected ? Colors.white : Colors.white.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(
        color: Colors.white.withValues(alpha: selected ? .9 : .2),
      ),
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? AppColors.forest : Colors.white,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.forest : Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 7, color: Color(0xFFB9F28C)),
        SizedBox(width: 5),
        Text(
          'LIVE',
          style: TextStyle(
            color: Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.w900,
            letterSpacing: .6,
          ),
        ),
      ],
    ),
  );
}

class _InlineHint extends StatelessWidget {
  const _InlineHint({
    required this.icon,
    required this.color,
    required this.text,
  });
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 17),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(color: color, fontSize: 11, height: 1.4),
          ),
        ),
      ],
    ),
  );
}
