import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import '../../widgets/bottom_safe_body.dart';
import 'community_board_screen.dart';
import 'community_roster_screen.dart';
import 'join_requests_screen.dart';

class CommunityDetailScreen extends StatefulWidget {
  const CommunityDetailScreen({super.key, required this.communityId});
  final dynamic communityId;
  @override
  State<CommunityDetailScreen> createState() => _CommunityDetailScreenState();
}

class _CommunityDetailScreenState extends State<CommunityDetailScreen>
    with SingleTickerProviderStateMixin {
  Map<String, dynamic>? community;
  bool loading = true;
  String? error;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);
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
    if (!mounted) return;
    setState(() {
      if (community == null) loading = true;
      error = null;
    });
    try {
      final response = await ApiClient().get(
        '/communities/${widget.communityId}',
      );
      if (mounted) setState(() => community = ApiClient.dataOf(response));
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = community ?? const <String, dynamic>{};
    final role = data['role']?.toString();
    final manager = role == 'owner' || role == 'admin';
    final type = data['type']?.toString();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: const Text('Detail komunitas'),
      ),
      body: BottomSafeBody(
        child: RefreshIndicator(
          color: AppColors.forest,
          onRefresh: _load,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, .04),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: loading
                ? ListView(
                    key: const ValueKey('community-detail-loading'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 190),
                      Center(child: CircularProgressIndicator()),
                    ],
                  )
                : error != null && community == null
                ? ListView(
                    key: const ValueKey('community-detail-error'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      _DetailStateCard(
                        title: 'Detail belum termuat',
                        message: error!,
                        onTap: _load,
                      ),
                    ],
                  )
                : ListView(
                    key: const ValueKey('community-detail-content'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                    children: [
                      _detailHero(data),
                      const SizedBox(height: 18),
                      const _CommunityDetailHeading(
                        title: 'Informasi komunitas',
                        icon: Icons.info_rounded,
                        color: Color(0xFF228B86),
                      ),
                      const SizedBox(height: 9),
                      _communityInformation(data),
                      if (data['code'] != null)
                        _inviteCode(data['code'].toString()),
                      if (type == 'family') ...[
                        const SizedBox(height: 18),
                        const _CommunityDetailHeading(
                          title: 'Aktivitas keluarga',
                          icon: Icons.directions_run_rounded,
                          color: Color(0xFF248FBA),
                        ),
                        const SizedBox(height: 9),
                        _button(
                          context,
                          'Papan aktivitas keluarga',
                          Icons.directions_run_rounded,
                          () => _open(
                            context,
                            CommunityBoardScreen(
                              communityId: widget.communityId,
                              kind: CommunityBoardKind.activities,
                            ),
                          ),
                          color: const Color(0xFF248FBA),
                          tint: const Color(0xFFE7F5FC),
                        ),
                      ],
                      if (manager) ...[
                        const SizedBox(height: 12),
                        const _CommunityDetailHeading(
                          title: 'Menu pengelola',
                          icon: Icons.admin_panel_settings_rounded,
                          color: Color(0xFF7166D8),
                        ),
                        const SizedBox(height: 9),
                        _button(
                          context,
                          'Antrean persetujuan',
                          Icons.how_to_reg_rounded,
                          () => _open(
                            context,
                            JoinRequestsScreen(communityId: widget.communityId),
                          ),
                          color: const Color(0xFF7166D8),
                          tint: const Color(0xFFF0EEFF),
                        ),
                        _button(
                          context,
                          'Daftar NIK warga',
                          Icons.list_alt_rounded,
                          () => _open(
                            context,
                            CommunityRosterScreen(
                              communityId: widget.communityId,
                            ),
                          ),
                          color: const Color(0xFF228B86),
                          tint: const Color(0xFFEAF7F4),
                        ),
                        _button(
                          context,
                          'Papan keselamatan gempa',
                          Icons.health_and_safety_rounded,
                          () => _open(
                            context,
                            CommunityBoardScreen(
                              communityId: widget.communityId,
                              kind: CommunityBoardKind.safety,
                            ),
                          ),
                          color: const Color(0xFFE2684F),
                          tint: const Color(0xFFFFF0EC),
                        ),
                      ],
                      if (error != null) ...[
                        const SizedBox(height: 12),
                        _DetailStateCard(
                          title: 'Pembaruan gagal',
                          message: error!,
                          onTap: _load,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _detailHero(Map<String, dynamic> data) {
    final family = data['type'] == 'family';
    final name = (data['name'] ?? 'Komunitas').toString();
    final tint = family ? const Color(0xFFB87420) : const Color(0xFF6357C6);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: family
              ? const [Color(0xFFB86B25), Color(0xFFE7A545), Color(0xFFF3D17B)]
              : const [Color(0xFF5149B8), Color(0xFF8378E6), Color(0xFFB3A5F5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: tint.withValues(alpha: .18),
            blurRadius: 20,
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
                Text(
                  family ? 'KOMUNITAS KELUARGA' : 'KOMUNITAS JAGARA',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    letterSpacing: .7,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    height: 1.15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 9),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Peran: ${data['role'] ?? 'member'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) =>
                Transform.scale(scale: 1 + .04 * _pulse.value, child: child),
            child: Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .2),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: .45)),
              ),
              child: Icon(
                family ? Icons.home_work_rounded : Icons.groups_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copyInviteCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    showNotice(context, 'Kode undangan disalin.');
  }

  Widget _inviteCode(String code) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF8F0),
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: const Color(0xFFD5EEDF)),
    ),
    child: Row(
      children: [
        Container(
          width: 39,
          height: 39,
          decoration: BoxDecoration(
            color: const Color(0xFFD9F0E2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.key_rounded, color: AppColors.forest),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'KODE UNDANGAN',
                style: TextStyle(
                  color: AppColors.forest,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .6,
                ),
              ),
              const SizedBox(height: 4),
              SelectableText(
                code,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .7,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Salin kode undangan',
          onPressed: () => _copyInviteCode(code),
          icon: const Icon(Icons.copy_rounded, color: AppColors.forest),
        ),
      ],
    ),
  );

  Widget _communityInformation(Map<String, dynamic> data) {
    final type = data['type']?.toString();
    final province = _firstValue(data, const ['province', 'province_name']);
    final city = _firstValue(data, const [
      'city',
      'city_name',
      'regency',
      'regency_name',
      'kabupaten_kota',
    ]);
    final district = _firstValue(data, const ['district', 'district_name']);
    final village = _firstValue(data, const [
      'village',
      'village_name',
      'subdistrict',
    ]);
    final rt = _firstValue(data, const ['rt', 'rt_number']);
    final rw = _firstValue(data, const ['rw', 'rw_number']);
    final address = _firstValue(data, const ['address', 'full_address']);
    final memberCount = _firstValue(data, const [
      'member_count',
      'members_count',
      'total_members',
    ]);
    final status = _firstValue(data, const ['status']);
    final hasDetails = [
      province,
      city,
      district,
      village,
      rt,
      rw,
      address,
      memberCount,
      status,
    ].any((value) => value != null && value.isNotEmpty);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8ECEA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D183C2D),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (type != null && type.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFF0EEFF),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.category_rounded,
                    color: Color(0xFF7166D8),
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _typeLabel(type),
                    style: const TextStyle(
                      color: Color(0xFF5D55B8),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          if (hasDetails) ...[
            if (type != null && type.isNotEmpty) const SizedBox(height: 13),
            if (province != null && province.isNotEmpty)
              _InformationRow(
                icon: Icons.public_rounded,
                label: 'Provinsi',
                value: province,
              ),
            if (city != null && city.isNotEmpty)
              _InformationRow(
                icon: Icons.location_city_rounded,
                label: 'Kabupaten / kota',
                value: city,
              ),
            if (district != null && district.isNotEmpty)
              _InformationRow(
                icon: Icons.location_city_rounded,
                label: 'Kecamatan',
                value: district,
              ),
            if (village != null && village.isNotEmpty)
              _InformationRow(
                icon: Icons.holiday_village_rounded,
                label: 'Desa / kelurahan',
                value: village,
              ),
            if (rt != null && rt.isNotEmpty)
              _InformationRow(
                icon: Icons.groups_2_rounded,
                label: 'RT',
                value: rt,
              ),
            if (rw != null && rw.isNotEmpty)
              _InformationRow(
                icon: Icons.groups_rounded,
                label: 'RW',
                value: rw,
              ),
            if (address != null && address.isNotEmpty)
              _InformationRow(
                icon: Icons.place_rounded,
                label: 'Alamat',
                value: address,
              ),
            if (memberCount != null && memberCount.isNotEmpty)
              _InformationRow(
                icon: Icons.people_alt_rounded,
                label: 'Jumlah anggota',
                value: memberCount,
              ),
            if (status != null && status.isNotEmpty)
              _InformationRow(
                icon: Icons.check_circle_outline_rounded,
                label: 'Status',
                value: status,
              ),
          ],
          if ((type == null || type.isEmpty) && !hasDetails)
            const Text(
              'Detail wilayah tidak tersedia.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
        ],
      ),
    );
  }

  String? _firstValue(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key]?.toString();
      if (value != null && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  String _typeLabel(String type) => switch (type) {
    'rt' => 'Komunitas RT',
    'rw' => 'Komunitas RW',
    'desa' => 'Komunitas desa',
    'instansi' => 'Komunitas instansi',
    'family' => 'Komunitas keluarga',
    'other' => 'Komunitas lainnya',
    _ => type,
  };

  Widget _button(
    BuildContext context,
    String label,
    IconData icon,
    VoidCallback onTap, {
    Color color = const Color(0xFF5D55B8),
    Color tint = const Color(0xFFECEBFF),
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 41,
                height: 41,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: color),
            ],
          ),
        ),
      ),
    ),
  );
  void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
}

class _CommunityDetailHeading extends StatelessWidget {
  const _CommunityDetailHeading({
    required this.title,
    required this.icon,
    required this.color,
  });
  final String title;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 31,
        height: 31,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
      const SizedBox(width: 9),
      Text(
        title,
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: 17,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}

class _DetailStateCard extends StatelessWidget {
  const _DetailStateCard({
    required this.title,
    required this.message,
    required this.onTap,
  });
  final String title;
  final String message;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1EE),
      borderRadius: BorderRadius.circular(19),
    ),
    child: Row(
      children: [
        const Icon(Icons.cloud_off_rounded, color: Color(0xFFC65B45)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                message,
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onTap,
          tooltip: 'Coba lagi',
          icon: const Icon(Icons.refresh_rounded, color: Color(0xFFC65B45)),
        ),
      ],
    ),
  );
}

class _InformationRow extends StatelessWidget {
  const _InformationRow({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Icon(icon, color: const Color(0xFF228B86), size: 17),
        const SizedBox(width: 8),
        SizedBox(
          width: 107,
          child: Text(
            label,
            style: const TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
