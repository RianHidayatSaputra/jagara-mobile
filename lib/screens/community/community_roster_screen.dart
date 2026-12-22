import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../utils/notice.dart';
import '../../widgets/api_data_card.dart';
import '../../widgets/bottom_safe_body.dart';

class CommunityRosterScreen extends StatefulWidget {
  const CommunityRosterScreen({super.key, required this.communityId});
  final dynamic communityId;
  @override
  State<CommunityRosterScreen> createState() => _CommunityRosterScreenState();
}

class _CommunityRosterScreenState extends State<CommunityRosterScreen> {
  List<dynamic> roster = const [];
  bool loading = true;
  bool uploading = false;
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
        '/communities/${widget.communityId}/roster',
      );
      if (mounted) setState(() => roster = ApiClient.listOf(result));
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _pickAndUpload() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt', 'xlsx', 'xls', 'pdf'],
    );
    if (picked.isEmpty) return;
    final file = picked.single;
    final bytes = await file.readAsBytes();
    setState(() => uploading = true);
    try {
      await ApiClient().upload(
        '/communities/${widget.communityId}/roster',
        fileName: file.name,
        bytes: bytes,
      );
      if (mounted) showNotice(context, 'Daftar NIK berhasil diunggah.');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Daftar NIK warga'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: BottomSafeBody(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          FilledButton.icon(
            onPressed: uploading ? null : _pickAndUpload,
            icon: const Icon(Icons.upload_file_rounded),
            label: Text(
              uploading ? 'Mengunggah…' : 'Import CSV/TXT/XLSX/XLS/PDF',
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Daftar ini berisi NIK warga yang boleh bergabung. Hanya pengelola yang bisa melihatnya.',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
          if (loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (error != null)
            TextButton(onPressed: _load, child: Text(error!))
          else
            ApiListView(
              items: roster,
              emptyText: 'Belum ada NIK warga.',
            ),
        ],
      ),
    ),
  );
}
