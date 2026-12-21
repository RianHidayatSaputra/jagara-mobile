import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/notification_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import '../../widgets/page_scaffold.dart';
import '../activity/activity_screen.dart';
import '../auth/welcome_screen.dart';
import '../community/community_screen.dart';
import '../earthquake/demo_earthquake_screen.dart';
import 'emergency_contacts_screen.dart';
import 'password_screen.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen>
    with SingleTickerProviderStateMixin {
  Map<String, dynamic>? profile;
  bool loading = true;
  bool loggingOut = false;
  String? error;
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2100),
  )..repeat(reverse: true);
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final result = await ApiClient().get('/auth/me');
      if (mounted) setState(() => profile = ApiClient.dataOf(result));
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari JAGARA?'),
        content: const Text('Token sesi perangkat ini akan dicabut.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => loggingOut = true);
    try {
      try {
        await NotificationService.instance.removeCurrentDevice();
      } on ApiException {
        /* Revoke account session even if device-token deletion failed. */
      }
      await ApiClient().post('/auth/logout', {}, authenticated: true);
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      await ApiClient().clearToken();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const WelcomeScreen()),
          (_) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: AppColors.forest,
    onRefresh: _load,
    child: PageScaffold(
      title: 'Akun',
      subtitle: 'Profil dan pengaturan keselamatan Anda.',
      children: [
        if (loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(22),
              child: CircularProgressIndicator(),
            ),
          )
        else if (profile != null)
          _profileCard()
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3EE),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_rounded, color: Color(0xFFC65B45)),
                const SizedBox(width: 10),
                Expanded(child: Text(error ?? 'Profil belum tersedia')),
                IconButton(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                  color: const Color(0xFFC65B45),
                  tooltip: 'Coba lagi',
                ),
              ],
            ),
          ),
        const SizedBox(height: 22),
        const _AccountSectionLabel(title: 'Menu akun'),
        const SizedBox(height: 10),
        _AccountMenuTile(
          icon: Icons.contact_phone_rounded,
          title: 'Kontak darurat',
          subtitle: 'Kelola orang yang dapat dihubungi',
          color: const Color(0xFFE64F60),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const EmergencyContactsScreen()),
          ),
        ),
        _AccountMenuTile(
          icon: Icons.groups_2_rounded,
          title: 'Komunitas',
          subtitle: 'Lihat ruang komunitas Anda',
          color: const Color(0xFF7166D8),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CommunityScreen()),
          ),
        ),
        _AccountMenuTile(
          icon: Icons.directions_walk_rounded,
          title: 'Gerak',
          subtitle: 'Aktivitas dan kebugaran',
          color: const Color(0xFF248FBA),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ActivityScreen()),
          ),
        ),
        _AccountMenuTile(
          icon: Icons.password_rounded,
          title: 'Ganti password',
          subtitle: 'Perbarui keamanan akun',
          color: const Color(0xFFCF8A2E),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PasswordScreen()),
          ),
        ),
        _AccountMenuTile(
          icon: Icons.science_outlined,
          title: 'Demo gempa',
          subtitle: 'Uji alert dan konfirmasi kondisi',
          color: const Color(0xFF3D7A68),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DemoEarthquakeScreen()),
          ),
        ),
        const SizedBox(height: 15),
        OutlinedButton.icon(
          onPressed: loggingOut ? null : _logout,
          icon: loggingOut
              ? const SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.logout_rounded),
          label: Text(loggingOut ? 'Keluar…' : 'Keluar dari akun'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB5222C),
            side: const BorderSide(color: Color(0xFFF0CDD0)),
            minimumSize: const Size.fromHeight(49),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _profileCard() {
    final name = (profile?['name'] ?? 'Profil JAGARA').toString();
    final phone = profile?['phone']?.toString();
    final verified = profile?['phone_verified_at'] != null;
    final checkInEnabled = profile?['check_in_enabled'];
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF075B46), Color(0xFF168A6B), Color(0xFF56C795)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x25108060),
            blurRadius: 20,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AnimatedBuilder(
                animation: _glow,
                builder: (context, child) => Transform.scale(
                  scale: 1 + .035 * _glow.value,
                  child: child,
                ),
                child: Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .2),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .45),
                    ),
                  ),
                  child: Text(
                    name.trim().isEmpty ? 'J' : name.trim()[0].toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 25,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AKUN JAGARA',
                      style: TextStyle(
                        color: Color(0xFFCFF5E2),
                        fontSize: 10,
                        letterSpacing: .8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (phone != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        phone,
                        style: const TextStyle(
                          color: Color(0xFFE3FFF0),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                Icons.verified_user_rounded,
                color: Color(0xFFD0FFE1),
                size: 22,
              ),
            ],
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 8,
            runSpacing: 7,
            children: [
              _ProfileBadge(
                icon: verified
                    ? Icons.verified_rounded
                    : Icons.phone_android_rounded,
                label: verified ? 'Nomor terverifikasi' : 'Verifikasi nomor',
              ),
              if (checkInEnabled is bool)
                _ProfileBadge(
                  icon: checkInEnabled
                      ? Icons.favorite_rounded
                      : Icons.pause_circle_filled_rounded,
                  label: checkInEnabled ? 'Pantau aktif' : 'Pantau dijeda',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccountMenuTile extends StatelessWidget {
  const _AccountMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 9),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: color.withValues(alpha: .11),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.black54, fontSize: 11),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.black38),
          ],
        ),
      ),
    ),
  );
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .17),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Colors.white, size: 13),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _AccountSectionLabel extends StatelessWidget {
  const _AccountSectionLabel({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: const TextStyle(
      color: AppColors.ink,
      fontSize: 17,
      fontWeight: FontWeight.w900,
    ),
  );
}
