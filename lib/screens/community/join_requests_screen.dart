import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../utils/notice.dart';
import '../../widgets/api_data_card.dart';
import '../../widgets/bottom_safe_body.dart';

class JoinRequestsScreen extends StatefulWidget {
  const JoinRequestsScreen({super.key, required this.communityId});
  final dynamic communityId;
  @override
  State<JoinRequestsScreen> createState() => _JoinRequestsScreenState();
}

class _JoinRequestsScreenState extends State<JoinRequestsScreen> {
  List<dynamic> requests = const [];
  bool loading = true;
  String? error;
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
    try {
      final result = await ApiClient().get(
        '/communities/${widget.communityId}/join-requests',
      );
      if (mounted) setState(() => requests = ApiClient.listOf(result));
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _decide(dynamic id, bool approve) async {
    String? reason;
    if (!approve) {
      final controller = TextEditingController();
      final result = await showDialog<String?>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Tolak pengajuan'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Alasan (opsional)'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Tolak'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (result == null) return;
      reason = result;
    }
    try {
      await ApiClient().post(
        '/communities/${widget.communityId}/join-requests/$id/${approve ? 'approve' : 'reject'}',
        approve ? {} : {'reason': reason},
        authenticated: true,
      );
      if (mounted) {
        showNotice(
          context,
          approve ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.',
        );
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Antrean bergabung'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: BottomSafeBody(
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Center(child: Text(error!))
          : requests.isEmpty
          ? const Center(child: Text('Tidak ada pengajuan menunggu.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final item in requests.whereType<Map<String, dynamic>>())
                  Card(
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ApiDataCard(data: item),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => _decide(item['id'], true),
                                  child: const Text('Setujui'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _decide(item['id'], false),
                                  child: const Text('Tolak'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );
}
