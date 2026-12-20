import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/location_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import '../../widgets/page_scaffold.dart';
import 'sos_detail_screen.dart';

class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({super.key});
  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen>
    with SingleTickerProviderStateMixin {
  List<dynamic> reports = const [];
  bool loading = true;
  bool sending = false;
  String? error;
  final _message = TextEditingController();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..repeat(reverse: true);
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pulse.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await ApiClient().get('/sos');
      if (mounted) setState(() => reports = ApiClient.listOf(result));
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Riwayat laporan gagal dimuat.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _confirmAndSend({
    String triggerType = 'manual',
    int? eventId,
  }) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kirim laporan darurat?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Laporan akan disimpan dan kontak darurat dapat dihubungi.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _message,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Pesan (opsional)',
                hintText: 'Contoh: Terjebak di dalam gedung',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD9363E),
            ),
            child: const Text('Kirim laporan'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() => sending = true);
    try {
      final position = await LocationService.instance.currentPosition();
      final result = await ApiClient().post('/sos', {
        'trigger_type': triggerType,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'location_accuracy_m': position.accuracy,
        'location_updated_at': position.timestamp.toUtc().toIso8601String(),
        'earthquake_event_id': eventId,
        'message': _message.text.trim().isEmpty ? null : _message.text.trim(),
      }, authenticated: true);
      final data = ApiClient.dataOf(result) ?? result;
      final id = data['id'];
      if (id != null && mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => SosDetailScreen(id: id)),
        );
      }
      await _load();
    } on LocationServiceException catch (e) {
      if (mounted) showNotice(context, e.message);
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: const Color(0xFFD9363E),
    onRefresh: _load,
    child: PageScaffold(
      title: 'SOS Darurat',
      subtitle: 'Kirim sinyal bantuan dengan lokasi terkini Anda.',
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFB92338), Color(0xFFE84850), Color(0xFFFF8A72)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2DD9363E),
                blurRadius: 23,
                offset: Offset(0, 11),
              ),
            ],
          ),
          child: Column(
            children: [
              AnimatedBuilder(
                animation: _pulse,
                builder: (context, child) => Transform.scale(
                  scale: 1 + (_pulse.value * .055),
                  child: child,
                ),
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .18),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .55),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.sos_rounded,
                    color: Colors.white,
                    size: 44,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Butuh bantuan sekarang?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.3,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Kirim laporan agar kontak darurat dapat mengetahui kondisi Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFFFFE9E6), height: 1.4),
              ),
              const SizedBox(height: 17),
              FilledButton.icon(
                onPressed: sending ? null : () => _confirmAndSend(),
                icon: sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sos_rounded),
                label: const Text('Kirim laporan darurat'),
                style: FilledButton.styleFrom(
                  foregroundColor: const Color(0xFFB92338),
                  backgroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 10),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.location_on_rounded,
                    color: Color(0xFFFFD8D2),
                    size: 15,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Lokasi terkini disertakan pada laporan',
                    style: TextStyle(color: Color(0xFFFFE9E6), fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Riwayat laporan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
            ),
            if (!loading && error == null && reports.isNotEmpty)
              Text(
                '${reports.length} laporan',
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
              color: const Color(0xFFD9363E),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (loading)
          const _HistoryLoadingCard()
        else if (error != null)
          _HistoryMessage(
            icon: Icons.cloud_off_rounded,
            color: const Color(0xFFD36B50),
            title: 'Riwayat tidak tersedia',
            message: error!,
            actionLabel: 'Coba lagi',
            onPressed: _load,
          )
        else if (reports.isEmpty)
          const _HistoryMessage(
            icon: Icons.inbox_rounded,
            color: Color(0xFF7668D7),
            title: 'Belum ada laporan',
            message: 'Laporan darurat yang dikirim akan tampil di sini.',
          )
        else
          for (var index = 0; index < reports.length; index++)
            if (reports[index] is Map<String, dynamic>)
              _SosHistoryCard(
                key: ValueKey(
                  (reports[index] as Map<String, dynamic>)['id'] ?? index,
                ),
                index: index,
                report: reports[index] as Map<String, dynamic>,
                onTap: () {
                  final id = (reports[index] as Map<String, dynamic>)['id'];
                  if (id != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => SosDetailScreen(id: id)),
                    );
                  }
                },
              ),
      ],
    ),
  );
}

class _SosHistoryCard extends StatelessWidget {
  const _SosHistoryCard({
    super.key,
    required this.index,
    required this.report,
    required this.onTap,
  });

  final int index;
  final Map<String, dynamic> report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = _SosStatus.from(report['status']?.toString());
    final message = report['message']?.toString();
    final date = (report['created_at'] ?? report['triggered_at'])?.toString();
    final trigger = report['trigger_type']?.toString();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 340 + (index.clamp(0, 5).toInt() * 60)),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 13 * (1 - progress)),
          child: child,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF183B30).withValues(alpha: .045),
              blurRadius: 13,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(19),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(19),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: status.color.withValues(alpha: .11),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(status.icon, color: status.color),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _triggerLabel(trigger),
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (date != null && date.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                date,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Color(0xFF94A099),
                        size: 14,
                      ),
                    ],
                  ),
                  if (message != null && message.isNotEmpty) ...[
                    const SizedBox(height: 11),
                    Text(
                      message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF59645F),
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 11),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: status.color.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(status.icon, size: 13, color: status.color),
                        const SizedBox(width: 5),
                        Text(
                          status.label,
                          style: TextStyle(
                            color: status.color,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _triggerLabel(String? type) => switch (type) {
    'safety_need_help' => 'Bantuan setelah gempa',
    'auto' => 'Laporan otomatis',
    'manual' => 'Laporan darurat',
    _ => 'Laporan darurat',
  };
}

class _SosStatus {
  const _SosStatus(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;

  factory _SosStatus.from(String? status) => switch (status) {
    'received' => const _SosStatus(
      'Laporan diterima',
      Icons.mark_email_read_rounded,
      Color(0xFF4C75CE),
    ),
    'notifying' => const _SosStatus(
      'Menghubungi kontak',
      Icons.campaign_rounded,
      Color(0xFFE29A36),
    ),
    'notified' => const _SosStatus(
      'Kontak telah diberi tahu',
      Icons.check_circle_rounded,
      Color(0xFF168568),
    ),
    'failed' => const _SosStatus(
      'Notifikasi gagal',
      Icons.error_rounded,
      Color(0xFFD9404D),
    ),
    'closed' => const _SosStatus(
      'Laporan ditutup',
      Icons.lock_rounded,
      Color(0xFF6C7780),
    ),
    _ => const _SosStatus(
      'Memeriksa status',
      Icons.sync_rounded,
      Color(0xFF7668D7),
    ),
  };
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({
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
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(21),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: color, size: 26),
        ),
        const SizedBox(height: 10),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 5),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black54, fontSize: 12, height: 1.4),
        ),
        if (actionLabel != null && onPressed != null) ...[
          const SizedBox(height: 10),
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

class _HistoryLoadingCard extends StatelessWidget {
  const _HistoryLoadingCard();

  @override
  Widget build(BuildContext context) => Container(
    height: 105,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(19),
    ),
    child: const SizedBox.square(
      dimension: 25,
      child: CircularProgressIndicator(
        color: Color(0xFFD9363E),
        strokeWidth: 2.5,
      ),
    ),
  );
}
