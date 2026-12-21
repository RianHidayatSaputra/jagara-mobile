import 'dart:async';

import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/notification_service.dart';
import '../../services/location_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import '../../widgets/api_data_card.dart';

class MonitorScreen extends StatefulWidget {
  const MonitorScreen({super.key});
  @override
  State<MonitorScreen> createState() => _MonitorScreenState();
}

class _MonitorScreenState extends State<MonitorScreen>
    with SingleTickerProviderStateMixin {
  final _api = ApiClient();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  )..repeat(reverse: true);

  bool enabled = true;
  bool loading = true;
  bool responding = false;
  bool updatingSetting = false;
  Map<String, dynamic>? pending;
  Map<String, dynamic>? settings;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await Future.wait([
        _api.get('/check-ins/settings'),
        _api.get('/check-ins/pending'),
      ]);
      if (!mounted) return;
      final loadedSettings = ApiClient.dataOf(result[0]);
      setState(() {
        settings = loadedSettings;
        enabled = loadedSettings?['enabled'] == true;
        pending = ApiClient.dataOf(result[1]);
      });
      final checkIn = pending;
      if (checkIn != null) {
        unawaited(NotificationService.instance.remindCheckIn(checkIn));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _toggle(bool value) async {
    final previous = enabled;
    setState(() {
      enabled = value;
      updatingSetting = true;
    });
    try {
      await _api.put('/check-ins/settings', {'enabled': value});
      await _load();
      if (mounted) {
        showNotice(
          context,
          value
              ? 'Pantau kondisi diaktifkan.'
              : 'Pantau kondisi dinonaktifkan.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => enabled = previous);
        showNotice(context, e.message);
      }
    } finally {
      if (mounted) setState(() => updatingSetting = false);
    }
  }

  Future<void> _respond(String answer) async {
    final id = pending?['id'];
    if (id == null) {
      showNotice(context, 'ID check-in tidak tersedia dari API.');
      return;
    }
    setState(() => responding = true);
    try {
      final body = <String, dynamic>{'answer': answer};
      try {
        final position = await LocationService.instance.currentPosition();
        body['latitude'] = position.latitude;
        body['longitude'] = position.longitude;
      } on LocationServiceException {
        // Check-in coordinates are optional in the API contract.
      }
      await _api.post('/check-ins/$id/respond', body, authenticated: true);
      if (!mounted) return;
      setState(() => pending = null);
      showNotice(
        context,
        answer == 'YA'
            ? 'Check-in tersimpan. Terima kasih.'
            : 'Jawaban tersimpan. Kontak darurat akan dihubungi.',
      );
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      if (mounted) setState(() => responding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pushed = ModalRoute.of(context)?.canPop ?? false;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: pushed ? AppBar(title: const Text('Pantau kondisi')) : null,
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          color: AppColors.forest,
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 30),
            children: [
              const Text(
                'Pantau kondisi',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.5,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Check-in sederhana untuk menjaga kabar Anda tetap terhubung.',
                style: TextStyle(color: Colors.black54, height: 1.35),
              ),
              const SizedBox(height: 18),
              _buildHero(),
              const SizedBox(height: 16),
              _buildSettingCard(),
              const SizedBox(height: 21),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Check-in hari ini',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Muat ulang',
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    color: AppColors.forest,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, .06),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: _buildCheckInContent(),
              ),
              if (settings != null) ...[
                const SizedBox(height: 18),
                _SectionLabel(
                  icon: Icons.tune_rounded,
                  title: 'Jadwal dan pengaturan',
                ),
                const SizedBox(height: 8),
                ApiDataCard(
                  data: settings!,
                  title: 'Dari server JAGARA',
                  excluded: const {'enabled'},
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F3FA),
                  borderRadius: BorderRadius.circular(17),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, color: Color(0xFF6673A7)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tidak menjawab bukan bukti terjadi kecelakaan. Pengingat dan eskalasi mengikuti jadwal server.',
                        style: TextStyle(
                          color: Color(0xFF505A7C),
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero() => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF1A8A68), Color(0xFF58C895), Color(0xFFA1E8B9)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(25),
      boxShadow: const [
        BoxShadow(
          color: Color(0x2A14815F),
          blurRadius: 22,
          offset: Offset(0, 10),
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
                  color: Colors.white.withValues(alpha: .2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'HARIAN • JAGARA',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    letterSpacing: .6,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 13),
              const Text(
                'Kabar baik\ndari Anda?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  height: 1.12,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Jawab check-in saat pertanyaan tersedia.',
                style: TextStyle(color: Color(0xFFE8FFF1), fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, -4 * _pulse.value),
            child: Transform.scale(scale: 1 + .04 * _pulse.value, child: child),
          ),
          child: Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .2),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .4)),
            ),
            child: const Icon(
              Icons.favorite_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildSettingCard() => AnimatedContainer(
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutCubic,
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
    decoration: BoxDecoration(
      color: enabled ? const Color(0xFFEAF8F0) : const Color(0xFFF2F3F5),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: enabled ? const Color(0xFFCDEDD9) : const Color(0xFFE5E7EA),
      ),
    ),
    child: Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: enabled ? AppColors.forest : const Color(0xFF89918D),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            enabled
                ? Icons.notifications_active_rounded
                : Icons.notifications_off_rounded,
            color: Colors.white,
            size: 21,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                enabled ? 'Pantau aktif' : 'Pantau nonaktif',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                enabled
                    ? 'Pengingat kondisi harian diizinkan.'
                    : 'Pengingat harian sedang dihentikan.',
                style: const TextStyle(color: Colors.black54, fontSize: 11),
              ),
            ],
          ),
        ),
        if (updatingSetting)
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          Switch.adaptive(
            value: enabled,
            activeTrackColor: AppColors.forest,
            onChanged: updatingSetting ? null : _toggle,
          ),
      ],
    ),
  );

  Widget _buildCheckInContent() {
    if (loading) {
      return const Padding(
        key: ValueKey('check-in-loading'),
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (error != null) {
      return _StateCard(
        key: const ValueKey('check-in-error'),
        icon: Icons.cloud_off_rounded,
        title: 'Check-in belum termuat',
        message: error!,
        tint: const Color(0xFFFFF0EF),
        accent: const Color(0xFFC65D52),
        actionLabel: 'Coba lagi',
        onTap: _load,
      );
    }
    if (pending == null) {
      return _StateCard(
        key: const ValueKey('check-in-empty'),
        icon: enabled
            ? Icons.check_circle_outline_rounded
            : Icons.pause_circle_outline_rounded,
        title: enabled ? 'Semua beres untuk sekarang' : 'Pantau sedang dijeda',
        message: enabled
            ? 'Belum ada check-in yang menunggu jawaban. Pertanyaan berikutnya muncul saat tersedia dari server.'
            : 'Aktifkan Pantau untuk menerima check-in harian dari server.',
        tint: enabled ? const Color(0xFFEAF7EF) : const Color(0xFFF1F2F4),
        accent: enabled ? AppColors.forest : const Color(0xFF7F8984),
      );
    }
    return _PendingCard(
      key: ValueKey('check-in-${pending!['id']}'),
      pending: pending!,
      responding: responding,
      onAnswer: _respond,
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({
    super.key,
    required this.pending,
    required this.responding,
    required this.onAnswer,
  });
  final Map<String, dynamic> pending;
  final bool responding;
  final ValueChanged<String> onAnswer;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFFE4EEE8)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0D102A1E),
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
              width: 37,
              height: 37,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF8F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.favorite_rounded,
                color: AppColors.forest,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Pertanyaan untuk Anda',
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (pending['created_at'] != null)
              Text(
                pending['created_at'].toString(),
                style: const TextStyle(color: Colors.black38, fontSize: 10),
              ),
          ],
        ),
        const SizedBox(height: 15),
        Text(
          (pending['question'] ?? 'Apakah kondisi Anda baik hari ini?')
              .toString(),
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 20,
            height: 1.2,
            letterSpacing: -.3,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _AnswerButton(
                label: 'YA, saya baik',
                icon: Icons.thumb_up_alt_rounded,
                color: AppColors.forest,
                tint: const Color(0xFFE9F7EF),
                enabled: !responding,
                onTap: () => onAnswer('YA'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _AnswerButton(
                label: 'TIDAK',
                icon: Icons.sos_rounded,
                color: const Color(0xFFC9444B),
                tint: const Color(0xFFFFEEEE),
                enabled: !responding,
                onTap: () => onAnswer('TIDAK'),
              ),
            ),
          ],
        ),
        if (responding)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(minHeight: 3),
          ),
      ],
    ),
  );
}

class _AnswerButton extends StatelessWidget {
  const _AnswerButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.tint,
    required this.enabled,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final Color color;
  final Color tint;
  final bool enabled;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: enabled ? 1 : .65,
    duration: const Duration(milliseconds: 180),
    child: Material(
      color: tint,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _StateCard extends StatelessWidget {
  const _StateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.tint,
    required this.accent,
    this.actionLabel,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String message;
  final Color tint;
  final Color accent;
  final String? actionLabel;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: tint,
      borderRadius: BorderRadius.circular(21),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .75),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(
                message,
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              if (actionLabel != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onTap,
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    actionLabel!,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.icon, required this.title});
  final IconData icon;
  final String title;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppColors.forest, size: 18),
      const SizedBox(width: 7),
      Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
      ),
    ],
  );
}
