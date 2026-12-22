import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../widgets/api_data_card.dart';
import '../../widgets/bottom_safe_body.dart';

enum CommunityBoardKind { safety, activities }

class CommunityBoardScreen extends StatefulWidget {
  const CommunityBoardScreen({
    super.key,
    required this.communityId,
    required this.kind,
  });
  final dynamic communityId;
  final CommunityBoardKind kind;
  @override
  State<CommunityBoardScreen> createState() => _CommunityBoardScreenState();
}

class _CommunityBoardScreenState extends State<CommunityBoardScreen> {
  Map<String, dynamic>? data;
  List<dynamic> items = const [];
  bool loading = true;
  String? error;
  String period = 'week';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    final path = widget.kind == CommunityBoardKind.safety
        ? '/communities/${widget.communityId}/safety-board'
        : '/communities/${widget.communityId}/activity-board';
    try {
      final response = await ApiClient().get(
        path,
        query: widget.kind == CommunityBoardKind.activities
            ? {'period': period}
            : null,
      );
      if (mounted) {
        final board = ApiClient.dataOf(response);
        final members = board?['members'];
        setState(() {
          data = board;
          items = members is List ? members : ApiClient.listOf(response);
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activities = widget.kind == CommunityBoardKind.activities;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(activities ? 'Aktivitas keluarga' : 'Papan keselamatan'),
      ),
      body: BottomSafeBody(
        child: activities ? _activityBoard() : _safetyBoard(),
      ),
    );
  }

  Widget _activityBoard() {
    final summary = data?['summary'];
    final summaryMap = summary is Map
        ? Map<String, dynamic>.from(summary)
        : const <String, dynamic>{};
    final members = items
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    return RefreshIndicator(
      color: AppColors.forest,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          const Text(
            'Jarak jalan dan lari anggota yang membagikan aktivitas.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              _periodChip('today', 'Hari ini'),
              _periodChip('week', 'Minggu ini'),
              _periodChip('all', 'Semua'),
            ],
          ),
          const SizedBox(height: 14),
          if (loading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (error != null)
            _BoardMessage(
              title: 'Papan belum termuat',
              message: error!,
              onTap: _load,
            )
          else ...[
            _summaryCard(summaryMap),
            const SizedBox(height: 16),
            const Text(
              'Anggota',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 9),
            if (members.isEmpty)
              const _BoardMessage(
                title: 'Belum ada anggota',
                message: 'Anggota keluarga akan muncul di sini.',
              )
            else
              for (final member in members) _memberCard(member),
            const SizedBox(height: 8),
            const Text(
              'Jarak hanya tampil jika anggota menyalakan berbagi di menu Gerak.',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _periodChip(String value, String label) {
    final selected = period == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: const Color(0xFFD9F0E2),
      labelStyle: TextStyle(
        color: selected ? AppColors.forest : AppColors.ink,
        fontWeight: FontWeight.w800,
      ),
      side: BorderSide(
        color: selected ? const Color(0xFFB7DCC8) : AppColors.line,
      ),
      onSelected: (_) {
        if (period == value) return;
        setState(() => period = value);
        _load();
      },
    );
  }

  Widget _summaryCard(Map<String, dynamic> summary) {
    final sharing = summary['members_sharing'];
    final total = summary['members_total'];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SummaryValue(
              label: 'Total jarak',
              value: _distanceText(summary['total_distance_m']),
            ),
          ),
          Container(width: 1, height: 42, color: AppColors.border),
          Expanded(
            child: _SummaryValue(
              label: 'Membagikan',
              value: sharing == null || total == null
                  ? '—'
                  : '$sharing dari $total',
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberCard(Map<String, dynamic> member) {
    final sharing = member['sharing'] == true;
    final name = (member['name'] ?? 'Anggota').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: sharing
                  ? const Color(0xFFE7F5FC)
                  : const Color(0xFFF1F2F4),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              sharing
                  ? Icons.directions_walk_rounded
                  : Icons.lock_outline_rounded,
              color: sharing ? const Color(0xFF248FBA) : AppColors.muted,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  sharing
                      ? _memberDetail(member)
                      : 'Belum membagikan aktivitas',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (sharing)
            Text(
              _distanceText(member['distance_m']),
              style: const TextStyle(
                color: AppColors.forest,
                fontWeight: FontWeight.w900,
              ),
            ),
        ],
      ),
    );
  }

  String _memberDetail(Map<String, dynamic> member) {
    final sessions = member['sessions'];
    final duration = _durationText(member['duration_seconds']);
    final sessionText = sessions is num ? '${sessions.round()} sesi' : null;
    return [?sessionText, ?duration].join(' • ');
  }

  String _distanceText(dynamic meters) {
    if (meters is! num) return '—';
    if (meters < 1000) return '${meters.round()} m';
    final km = meters / 1000;
    return '${km.toStringAsFixed(km >= 10 ? 1 : 2)} km';
  }

  String? _durationText(dynamic seconds) {
    if (seconds is! num) return null;
    final minutes = seconds ~/ 60;
    if (minutes < 60) return '$minutes menit';
    return '${minutes ~/ 60} jam ${minutes % 60} menit';
  }

  Widget _safetyBoard() => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      if (loading)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(),
          ),
        )
      else if (error != null)
        TextButton(onPressed: _load, child: Text(error!))
      else ...[
        if (data != null) ApiDataCard(data: data!, title: 'Ringkasan'),
        const SizedBox(height: 12),
        ApiListView(
          items: items,
          emptyText: 'Papan belum memiliki respons untuk event ini.',
        ),
        const Text(
          'BELUM_MERESPONS bukan bukti warga celaka.',
          style: TextStyle(color: Colors.black54, fontSize: 12),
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
  Widget build(BuildContext context) => Column(
    children: [
      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
      const SizedBox(height: 4),
      Text(
        value,
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}

class _BoardMessage extends StatelessWidget {
  const _BoardMessage({required this.title, required this.message, this.onTap});
  final String title;
  final String message;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
        if (onTap != null)
          TextButton(onPressed: onTap, child: const Text('Coba lagi')),
      ],
    ),
  );
}
