import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import '../../widgets/api_data_card.dart';
import '../../widgets/page_scaffold.dart';
import 'community_create_screen.dart';
import 'community_detail_screen.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen>
    with SingleTickerProviderStateMixin {
  List<dynamic> communities = const [];
  bool loading = true;
  String? error;
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  )..repeat(reverse: true);
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await ApiClient().get('/communities/mine');
      if (mounted) setState(() => communities = ApiClient.listOf(result));
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _join() async {
    final code = TextEditingController();
    final nik = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gabung komunitas'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: code,
              decoration: const InputDecoration(labelText: 'Kode undangan'),
            ),
            TextField(
              controller: nik,
              keyboardType: TextInputType.number,
              maxLength: 16,
              decoration: const InputDecoration(labelText: 'NIK 16 digit'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kirim pengajuan'),
          ),
        ],
      ),
    );
    if (ok != true) {
      code.dispose();
      nik.dispose();
      return;
    }
    try {
      final result = await ApiClient().post('/communities/join', {
        'code': code.text.trim(),
        'nik': nik.text.trim(),
      }, authenticated: true);
      final data = ApiClient.dataOf(result) ?? result;
      if (mounted) {
        showNotice(
          context,
          data['pending_approval'] == true ||
                  data['status'] == 'pending_approval'
              ? 'Pengajuan menunggu persetujuan pengelola.'
              : 'Berhasil bergabung dengan komunitas.',
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      code.dispose();
      nik.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.15,
    child: RefreshIndicator(
      color: AppColors.forest,
      onRefresh: _load,
      child: PageScaffold(
        title: 'Komunitas',
        subtitle: 'Saling terhubung dan jaga warga bersama.',
        topPadding: 42,
        children: [
          _hero(),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _join,
                  icon: const Icon(Icons.group_add_rounded),
                  label: const Text('Gabung'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFECEBFF),
                    foregroundColor: const Color(0xFF6357C6),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    final created = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const CommunityCreateScreen(),
                      ),
                    );
                    if (created == true && context.mounted) {
                      showNotice(context, 'Komunitas berhasil dibuat.');
                      await _load();
                    }
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Buat'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.forest,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 21, bottom: 9),
            child: Text(
              'Komunitas Anda',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutCubic,
            child: loading
                ? const Padding(
                    key: ValueKey('community-loading'),
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : error != null
                ? _CommunityStateCard(
                    key: const ValueKey('community-error'),
                    icon: Icons.cloud_off_rounded,
                    title: 'Komunitas belum termuat',
                    body: error!,
                    onTap: _load,
                  )
                : communities.isEmpty
                ? const _CommunityStateCard(
                    key: ValueKey('community-empty'),
                    icon: Icons.diversity_3_rounded,
                    title: 'Mulai terhubung',
                    body:
                        'Anda belum memiliki komunitas. Gabung dengan kode atau buat komunitas baru.',
                  )
                : Column(
                    key: const ValueKey('community-list'),
                    children: communities
                        .whereType<Map<String, dynamic>>()
                        .map(_communityCard)
                        .toList(),
                  ),
          ),
          const SizedBox(height: 10),
          const ApiDataCard(
            data: {
              'roster': 'Import dan akses roster memerlukan peran owner/admin.',
              'activity board':
                  'Papan aktivitas hanya tersedia untuk komunitas family.',
            },
            title: 'Akses komunitas',
          ),
        ],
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
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [
        BoxShadow(
          color: Color(0x2A655BCB),
          blurRadius: 20,
          offset: Offset(0, 9),
        ),
      ],
    ),
    child: Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BERSAMA LEBIH SIAP',
                style: TextStyle(
                  color: Color(0xFFE8E5FF),
                  fontSize: 10,
                  letterSpacing: .7,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Komunitas yang\nsaling menjaga.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Buat atau bergabung dengan komunitas Anda.',
                style: TextStyle(
                  color: Color(0xFFF0EDFF),
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        AnimatedBuilder(
          animation: _float,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, -5 * _float.value),
            child: child,
          ),
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .2),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .4)),
            ),
            child: const Icon(
              Icons.diversity_3_rounded,
              color: Colors.white,
              size: 32,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _communityCard(Map<String, dynamic> community) {
    final nested = community['community'];
    final details = nested is Map<String, dynamic>
        ? nested
        : nested is Map
        ? Map<String, dynamic>.from(nested)
        : community;
    final id = nested is Map
        ? details['id'] ?? community['community_id']
        : community['community_id'] ?? community['id'];
    final name =
        details['name'] ?? community['name'] ?? community['community_name'];
    final type =
        details['type'] ?? community['type'] ?? community['community_type'];
    final role = community['role'] ?? details['role'] ?? 'member';
    final family = type == 'family';
    final color = family ? const Color(0xFFDB8B33) : const Color(0xFF5F64C9);
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 9),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        onTap: id == null
            ? null
            : () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CommunityDetailScreen(communityId: id),
                ),
              ),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 45,
                height: 45,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  family ? Icons.home_work_rounded : Icons.groups_rounded,
                  color: color,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (name ?? 'Nama komunitas tidak tersedia').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Peran: $role',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded, color: color, size: 15),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommunityStateCard extends StatelessWidget {
  const _CommunityStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F0FF),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: const Color(0xFF6357C6)),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        if (onTap != null)
          IconButton(
            onPressed: onTap,
            tooltip: 'Coba lagi',
            icon: const Icon(Icons.refresh_rounded, color: Color(0xFF6357C6)),
          ),
      ],
    ),
  );
}
