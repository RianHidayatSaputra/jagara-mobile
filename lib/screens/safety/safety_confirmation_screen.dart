import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../services/location_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import '../../utils/safety_status.dart';
import '../../widgets/bottom_safe_body.dart';
import '../emergency/sos_detail_screen.dart';

class SafetyConfirmationScreen extends StatefulWidget {
  const SafetyConfirmationScreen({super.key, required this.event});
  final Map<String, dynamic> event;

  @override
  State<SafetyConfirmationScreen> createState() =>
      _SafetyConfirmationScreenState();
}

class _SafetyConfirmationScreenState extends State<SafetyConfirmationScreen> {
  final ApiClient _api = ApiClient();
  Map<String, dynamic>? _status;
  bool _loading = true;
  bool _sending = false;
  bool _sendingSos = false;
  String? _error;

  int? get _eventId => int.tryParse(
    '${widget.event['earthquake_event_id'] ?? widget.event['id']}',
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_eventId == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'ID event gempa tidak disediakan oleh API.';
        });
      }
      return;
    }
    try {
      final result = await _api.get(
        '/safety-confirmations',
        query: {'earthquake_event_id': '$_eventId'},
      );
      if (mounted) setState(() => _status = ApiClient.dataOf(result));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Status konfirmasi gagal dimuat.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _respond(String status) async {
    if (_sending || isSafetyChoiceLocked(_status?['status']?.toString())) {
      return;
    }
    setState(() => _sending = true);
    await NotificationService.instance.dismissEarthquakeAlert(_eventId);
    try {
      final body = <String, dynamic>{
        'earthquake_event_id': _eventId,
        'status': status,
      };
      try {
        final location = await LocationService.instance.currentPosition();
        body['latitude'] = location.latitude;
        body['longitude'] = location.longitude;
      } on LocationServiceException {
        // Coordinates are optional in the API contract.
      }
      final response = await _api.post(
        '/safety-confirmations',
        body,
        authenticated: true,
      );
      if (!mounted) return;
      setState(() {
        _status = ApiClient.dataOf(response);
        _error = null;
      });
      await NotificationService.instance.dismissEarthquakeAlert(_eventId);
      if (!mounted) return;
      showNotice(
        context,
        status == 'AMAN'
            ? 'Status aman tersimpan.'
            : 'Permintaan bantuan tersimpan. Kontak darurat akan dihubungi.',
      );
      if (status == 'AMAN') Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } catch (_) {
      if (mounted) showNotice(context, 'Konfirmasi gagal dikirim.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendEmergencyReport() async {
    if (_sendingSos) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.sos_rounded, color: Color(0xFFD9404D)),
        title: const Text('Kirim laporan darurat?'),
        content: const Text(
          'Server akan meneruskan laporan ini ke kontak darurat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD9404D),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _sendingSos = true);
    try {
      final position = await LocationService.instance.currentPosition();
      final result = await _api.post('/sos', {
        'trigger_type': 'safety_need_help',
        'latitude': position.latitude,
        'longitude': position.longitude,
        'location_accuracy_m': position.accuracy,
        'location_updated_at': position.timestamp.toUtc().toIso8601String(),
        'earthquake_event_id': _eventId,
        'message': 'Meminta bantuan setelah alert gempa.',
      }, authenticated: true);
      final data = ApiClient.dataOf(result) ?? result;
      if (mounted && data['id'] != null) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => SosDetailScreen(id: data['id'])),
        );
      }
    } on LocationServiceException catch (e) {
      if (mounted) showNotice(context, e.message);
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } catch (_) {
      if (mounted) showNotice(context, 'Laporan darurat gagal dikirim.');
    } finally {
      if (mounted) setState(() => _sendingSos = false);
    }
  }

  Future<void> _confirmHelp() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFD9404D)),
        title: const Text('Kirim permintaan bantuan?'),
        content: const Text(
          'Kontak darurat dan pengelola komunitas dapat diberi tahu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD9404D),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _respond('BUTUH_BANTUAN');
  }

  @override
  Widget build(BuildContext context) {
    final region = (widget.event['region'] ?? 'Gempa terdeteksi').toString();
    final status = _status?['status']?.toString();
    final isHelpNeeded = status == 'BUTUH_BANTUAN';
    final locked = isSafetyChoiceLocked(status);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Konfirmasi kondisi',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: BottomSafeBody(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
          children: [
            _Entrance(
              child: _SafetyHero(
                region: region,
                magnitude: widget.event['magnitude'],
                date: (widget.event['datetime'] ?? widget.event['occurred_at'])
                    ?.toString(),
              ),
            ),
            if (widget.event['match_type'] == 'epicenter_proximity') ...[
              const SizedBox(height: 12),
              const _NoticeCard(
                icon: Icons.info_outline_rounded,
                color: Color(0xFF4C75CE),
                text:
                    'Lokasi dekat pusat gempa adalah estimasi, bukan kepastian bahaya.',
              ),
            ],
            const SizedBox(height: 17),
            _StatusCard(status: status, loading: _loading, error: _error),
            if (!locked && !_loading) ...[
              const SizedBox(height: 20),
              const Text(
                'Bagaimana kondisi Anda?',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 13),
              _ResponseCard(
                title: 'Saya AMAN',
                subtitle: 'Kirim kabar bahwa Anda dalam kondisi aman.',
                icon: Icons.check_circle_rounded,
                color: const Color(0xFF158768),
                tint: const Color(0xFFE3F5ED),
                selected: false,
                loading: _sending,
                onTap: _sending ? null : () => _respond('AMAN'),
              ),
              const SizedBox(height: 10),
              _ResponseCard(
                title: 'BUTUH BANTUAN',
                subtitle: 'Beri tahu kontak darurat dan pengelola komunitas.',
                icon: Icons.health_and_safety_rounded,
                color: const Color(0xFFD9404D),
                tint: const Color(0xFFFFECEC),
                selected: false,
                loading: _sending,
                onTap: _sending ? null : _confirmHelp,
              ),
              const SizedBox(height: 18),
              const _NoticeCard(
                icon: Icons.hourglass_bottom_rounded,
                color: Color(0xFF9872C8),
                text:
                    'BELUM_MERESPONS adalah status sistem dan bukan bukti kecelakaan. Batas waktu konfirmasi mengikuti server.',
              ),
            ],
            if (isHelpNeeded) ...[
              const SizedBox(height: 12),
              _SosActionCard(loading: _sendingSos, onTap: _sendEmergencyReport),
            ],
          ],
        ),
      ),
    );
  }
}

class _SafetyHero extends StatelessWidget {
  const _SafetyHero({
    required this.region,
    required this.magnitude,
    required this.date,
  });

  final String region;
  final dynamic magnitude;
  final String? date;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF5149B8), Color(0xFF7967D8), Color(0xFFAA7AD7)],
      ),
      borderRadius: BorderRadius.circular(25),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF6655C8).withValues(alpha: .18),
          blurRadius: 22,
          offset: const Offset(0, 9),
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
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'CEK KONDISI ANDA',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 11),
              Text(
                region,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (date != null && date!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  date!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .82),
                    fontSize: 11,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (magnitude != null) ...[
          const SizedBox(width: 10),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: .75, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .17),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: .34)),
              ),
              child: Center(
                child: Text(
                  magnitude.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.status,
    required this.loading,
    required this.error,
  });

  final String? status;
  final bool loading;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'AMAN' => const Color(0xFF158768),
      'BUTUH_BANTUAN' => const Color(0xFFD9404D),
      'BELUM_MERESPONS' => const Color(0xFFB77A25),
      _ => const Color(0xFF6673B8),
    };
    final label = status?.replaceAll('_', ' ') ?? 'Belum ada konfirmasi';
    return Container(
      padding: const EdgeInsets.all(15),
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
              color: color.withValues(alpha: .11),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              loading
                  ? Icons.sync_rounded
                  : status == 'AMAN'
                  ? Icons.check_circle_rounded
                  : status == 'BUTUH_BANTUAN'
                  ? Icons.warning_rounded
                  : Icons.pending_actions_rounded,
              color: color,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Status Anda',
                  style: TextStyle(color: Colors.black54, fontSize: 11),
                ),
                const SizedBox(height: 3),
                Text(
                  loading ? 'Memeriksa status…' : label,
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (error != null && !loading)
                  Text(
                    error!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black45, fontSize: 11),
                  ),
              ],
            ),
          ),
          if (loading)
            const SizedBox.square(
              dimension: 17,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }
}

class _ResponseCard extends StatelessWidget {
  const _ResponseCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.tint,
    required this.selected,
    required this.loading,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color tint;
  final bool selected;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 220),
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: selected ? color : color.withValues(alpha: .13),
        width: selected ? 1.7 : 1,
      ),
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .8),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: color,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF59635F),
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (loading)
                SizedBox.square(
                  dimension: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: color,
                  ),
                )
              else
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.arrow_forward_rounded,
                  color: color,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SosActionCard extends StatelessWidget {
  const _SosActionCard({required this.loading, required this.onTap});
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFB9283C), Color(0xFFE64E56)],
      ),
      borderRadius: BorderRadius.circular(18),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFFD9404D).withValues(alpha: .16),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              const Icon(Icons.sos_rounded, color: Colors.white, size: 27),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kirim laporan darurat',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Sertakan lokasi terkini ke kontak darurat.',
                      style: TextStyle(color: Color(0xFFFFE8E8), fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (loading)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              else
                const Icon(Icons.arrow_forward_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    ),
  );
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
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
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 18),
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
        offset: Offset(0, 16 * (1 - progress)),
        child: child,
      ),
    ),
    child: child,
  );
}
