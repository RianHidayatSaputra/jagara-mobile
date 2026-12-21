import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../widgets/bottom_safe_body.dart';

class SosDetailScreen extends StatefulWidget {
  const SosDetailScreen({super.key, required this.id});
  final dynamic id;

  @override
  State<SosDetailScreen> createState() => _SosDetailScreenState();
}

class _SosDetailScreenState extends State<SosDetailScreen> {
  Timer? _poller;
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _load();
    _poller = Timer.periodic(const Duration(seconds: 6), (_) => _load());
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final result = await ApiClient().get('/sos/${widget.id}');
      if (!mounted) return;
      final data = ApiClient.dataOf(result);
      final status = data?['status']?.toString();
      setState(() {
        _data = data;
        _error = data == null ? 'Detail laporan tidak tersedia.' : null;
        _loading = false;
      });
      if (['notified', 'failed', 'closed'].contains(status)) {
        _poller?.cancel();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Status laporan gagal dimuat.';
          _loading = false;
        });
      }
    } finally {
      _refreshing = false;
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _data?['status']?.toString();
    final presentation = _SosStatusPresentation.from(status);
    final isActive = status == 'received' || status == 'notifying';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Status laporan darurat',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Perbarui status',
            onPressed: _refreshing ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: BottomSafeBody(
        child: RefreshIndicator(
          color: const Color(0xFFD9404D),
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
            children: [
              if (_loading && _data == null)
                const _StatusLoadingCard()
              else if (_data == null)
                _StatusErrorCard(
                  message: _error ?? 'Status tidak tersedia.',
                  onRetry: _load,
                )
              else ...[
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: _StatusHero(
                    key: ValueKey(status),
                    presentation: presentation,
                    reportId: widget.id.toString(),
                    active: isActive,
                  ),
                ),
                if (status == 'received' ||
                    status == 'notifying' ||
                    status == 'notified') ...[
                  const SizedBox(height: 15),
                  _StatusProgress(status: status!),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  _StatusErrorCard(message: _error!, onRetry: _load),
                ],
                const SizedBox(height: 19),
                const _SectionHeading(title: 'Ringkasan laporan'),
                const SizedBox(height: 9),
                _ReportInfoCard(data: _data!, fallbackId: widget.id.toString()),
                const SizedBox(height: 15),
                if (isActive) const _AutoRefreshNote(),
                if (!isActive)
                  OutlinedButton.icon(
                    onPressed: _refreshing ? null : _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Perbarui status'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SosStatusPresentation {
  const _SosStatusPresentation({
    required this.title,
    required this.message,
    required this.icon,
    required this.color,
    required this.gradient,
  });

  final String title;
  final String message;
  final IconData icon;
  final Color color;
  final List<Color> gradient;

  factory _SosStatusPresentation.from(String? status) => switch (status) {
    'received' => const _SosStatusPresentation(
      title: 'Laporan diterima',
      message: 'Laporan Anda sudah tersimpan di JAGARA.',
      icon: Icons.mark_email_read_rounded,
      color: Color(0xFF4C75CE),
      gradient: [Color(0xFF3F67C5), Color(0xFF6E8EE4)],
    ),
    'notifying' => const _SosStatusPresentation(
      title: 'Kontak sedang dihubungi',
      message: 'Permintaan diterima dan notifikasi sedang diproses.',
      icon: Icons.campaign_rounded,
      color: Color(0xFFE09A32),
      gradient: [Color(0xFFD47D29), Color(0xFFF1B64D)],
    ),
    'notified' => const _SosStatusPresentation(
      title: 'Kontak telah diberi tahu',
      message: 'Notifikasi ke kontak darurat telah terkirim.',
      icon: Icons.check_circle_rounded,
      color: Color(0xFF168568),
      gradient: [Color(0xFF08785E), Color(0xFF39B68A)],
    ),
    'failed' => const _SosStatusPresentation(
      title: 'Notifikasi gagal',
      message: 'Pengiriman notifikasi gagal. Hubungi bantuan secara langsung.',
      icon: Icons.error_rounded,
      color: Color(0xFFD9404D),
      gradient: [Color(0xFFB9283C), Color(0xFFE65B60)],
    ),
    'closed' => const _SosStatusPresentation(
      title: 'Laporan ditutup',
      message: 'Laporan darurat ini telah ditutup.',
      icon: Icons.lock_rounded,
      color: Color(0xFF68757E),
      gradient: [Color(0xFF52616B), Color(0xFF89969E)],
    ),
    _ => const _SosStatusPresentation(
      title: 'Memeriksa status laporan',
      message: 'JAGARA sedang mengambil status terbaru laporan Anda.',
      icon: Icons.sync_rounded,
      color: Color(0xFF7668D7),
      gradient: [Color(0xFF5149B8), Color(0xFF907BE0)],
    ),
  };
}

class _StatusHero extends StatelessWidget {
  const _StatusHero({
    super.key,
    required this.presentation,
    required this.reportId,
    required this.active,
  });

  final _SosStatusPresentation presentation;
  final String reportId;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: presentation.gradient,
      ),
      borderRadius: BorderRadius.circular(25),
      boxShadow: [
        BoxShadow(
          color: presentation.color.withValues(alpha: .2),
          blurRadius: 20,
          offset: const Offset(0, 8),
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
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .17),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'LAPORAN #$reportId',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .8,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                presentation.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                presentation.message,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .88),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              if (active) ...[
                const SizedBox(height: 11),
                const _CheckingBadge(),
              ],
            ],
          ),
        ),
        const SizedBox(width: 9),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: .75, end: 1),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .17),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .33)),
            ),
            child: Icon(presentation.icon, color: Colors.white, size: 31),
          ),
        ),
      ],
    ),
  );
}

class _CheckingBadge extends StatelessWidget {
  const _CheckingBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(20),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 11,
          child: CircularProgressIndicator(
            strokeWidth: 1.7,
            color: Colors.white,
          ),
        ),
        SizedBox(width: 7),
        Text(
          'Memperbarui otomatis',
          style: TextStyle(color: Colors.white, fontSize: 10),
        ),
      ],
    ),
  );
}

class _StatusProgress extends StatelessWidget {
  const _StatusProgress({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final activeStep = status == 'received'
        ? 0
        : status == 'notifying'
        ? 1
        : 2;
    const labels = ['Diterima', 'Menghubungi', 'Terkirim'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (var index = 0; index < labels.length; index++) ...[
            Expanded(
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 29,
                    height: 29,
                    decoration: BoxDecoration(
                      color: index <= activeStep
                          ? const Color(0xFF168568)
                          : const Color(0xFFE9EFEB),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      index < activeStep
                          ? Icons.check_rounded
                          : _stepIcon(index),
                      color: index <= activeStep
                          ? Colors.white
                          : Colors.black38,
                      size: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[index],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: index <= activeStep
                          ? AppColors.ink
                          : Colors.black45,
                      fontSize: 10,
                      fontWeight: index == activeStep
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (index < labels.length - 1)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.only(bottom: 19),
                  color: index < activeStep
                      ? const Color(0xFF55B89B)
                      : const Color(0xFFE6ECE8),
                ),
              ),
          ],
        ],
      ),
    );
  }

  IconData _stepIcon(int index) => switch (index) {
    0 => Icons.mark_email_read_rounded,
    1 => Icons.campaign_rounded,
    _ => Icons.check_rounded,
  };
}

class _ReportInfoCard extends StatelessWidget {
  const _ReportInfoCard({required this.data, required this.fallbackId});
  final Map<String, dynamic> data;
  final String fallbackId;

  @override
  Widget build(BuildContext context) {
    final fields = <(String, String, IconData)>[];
    final trigger = data['trigger_type']?.toString();
    final date = (data['created_at'] ?? data['triggered_at'])?.toString();
    final message = data['message']?.toString();
    final eventId = data['earthquake_event_id'];
    final latitude = data['latitude'];
    final longitude = data['longitude'];
    fields.add((
      'Nomor laporan',
      '#${data['id'] ?? fallbackId}',
      Icons.tag_rounded,
    ));
    if (trigger != null && trigger.isNotEmpty) {
      fields.add(('Jenis laporan', _triggerLabel(trigger), Icons.sos_rounded));
    }
    if (date != null && date.isNotEmpty) {
      fields.add(('Waktu dibuat', date, Icons.schedule_rounded));
    }
    if (message != null && message.isNotEmpty) {
      fields.add(('Pesan', message, Icons.chat_bubble_outline_rounded));
    }
    if (eventId != null) {
      fields.add(('Event gempa', '#$eventId', Icons.vibration_rounded));
    }
    if (latitude != null && longitude != null) {
      fields.add((
        'Koordinat',
        '$latitude, $longitude',
        Icons.location_on_outlined,
      ));
    }
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var index = 0; index < fields.length; index++) ...[
            if (index > 0) const Divider(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  fields[index].$3,
                  color: const Color(0xFF7668D7),
                  size: 18,
                ),
                const SizedBox(width: 9),
                SizedBox(
                  width: 92,
                  child: Text(
                    fields[index].$1,
                    style: const TextStyle(color: Colors.black54, fontSize: 11),
                  ),
                ),
                Expanded(
                  child: Text(
                    fields[index].$2,
                    style: const TextStyle(
                      color: AppColors.ink,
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

  String _triggerLabel(String type) => switch (type) {
    'safety_need_help' => 'Bantuan setelah gempa',
    'auto' => 'Laporan otomatis',
    'manual' => 'Laporan darurat',
    _ => type,
  };
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(
        Icons.receipt_long_rounded,
        color: Color(0xFFD9404D),
        size: 19,
      ),
      const SizedBox(width: 7),
      Text(
        title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
      ),
    ],
  );
}

class _AutoRefreshNote extends StatelessWidget {
  const _AutoRefreshNote();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF3FF),
      borderRadius: BorderRadius.circular(14),
    ),
    child: const Row(
      children: [
        Icon(Icons.autorenew_rounded, color: Color(0xFF4C75CE), size: 18),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Status diperiksa otomatis selama laporan masih diproses.',
            style: TextStyle(
              color: Color(0xFF3E619E),
              fontSize: 11,
              height: 1.35,
            ),
          ),
        ),
      ],
    ),
  );
}

class _StatusLoadingCard extends StatelessWidget {
  const _StatusLoadingCard();

  @override
  Widget build(BuildContext context) => Container(
    height: 160,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(23),
    ),
    child: const CircularProgressIndicator(color: Color(0xFFD9404D)),
  );
}

class _StatusErrorCard extends StatelessWidget {
  const _StatusErrorCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        const Icon(Icons.cloud_off_rounded, color: Color(0xFFD36B50), size: 29),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black54, fontSize: 12),
        ),
        const SizedBox(height: 9),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}
