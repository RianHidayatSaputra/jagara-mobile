import 'package:flutter/material.dart';
import '../../services/api_client.dart';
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
        setState(() {
          data = ApiClient.dataOf(response);
          items = ApiClient.listOf(response);
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.kind == CommunityBoardKind.safety
            ? 'Papan keselamatan'
            : 'Papan aktivitas family',
      ),
    ),
    body: BottomSafeBody(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (widget.kind == CommunityBoardKind.activities)
            DropdownButtonFormField<String>(
              initialValue: period,
              decoration: const InputDecoration(labelText: 'Periode'),
              items: const [
                DropdownMenuItem(value: 'today', child: Text('Hari ini')),
                DropdownMenuItem(value: 'week', child: Text('Minggu ini')),
                DropdownMenuItem(value: 'all', child: Text('Semua')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => period = value);
                  _load();
                }
              },
            ),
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
              emptyText: widget.kind == CommunityBoardKind.safety
                  ? 'Papan belum memiliki respons untuk event ini.'
                  : 'Belum ada aktivitas yang dibagikan.',
            ),
            if (widget.kind == CommunityBoardKind.safety)
              const Text(
                'BELUM_MERESPONS bukan bukti warga celaka.',
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
          ],
        ],
      ),
    ),
  );
}
