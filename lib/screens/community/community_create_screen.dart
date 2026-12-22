import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../utils/notice.dart';
import '../../widgets/api_data_card.dart';
import '../../widgets/bottom_safe_body.dart';

class CommunityCreateScreen extends StatefulWidget {
  const CommunityCreateScreen({super.key});
  @override
  State<CommunityCreateScreen> createState() => _CommunityCreateScreenState();
}

class _CommunityCreateScreenState extends State<CommunityCreateScreen> {
  final _name = TextEditingController();
  final _district = TextEditingController();
  final _village = TextEditingController();
  final _rt = TextEditingController();
  final _rw = TextEditingController();
  final _roster = TextEditingController();
  String type = 'rt';
  bool saving = false;
  Map<String, dynamic>? result;
  @override
  void dispose() {
    _name.dispose();
    _district.dispose();
    _village.dispose();
    _rt.dispose();
    _rw.dispose();
    _roster.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Buat komunitas')),
    body: BottomSafeBody(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          DropdownButtonFormField<String>(
            initialValue: type,
            decoration: const InputDecoration(labelText: 'Jenis komunitas'),
            items: const [
              DropdownMenuItem(value: 'rt', child: Text('RT')),
              DropdownMenuItem(value: 'rw', child: Text('RW')),
              DropdownMenuItem(value: 'desa', child: Text('Desa')),
              DropdownMenuItem(value: 'instansi', child: Text('Instansi')),
              DropdownMenuItem(value: 'family', child: Text('Family')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => type = value);
            },
          ),
          const SizedBox(height: 10),
          _field(_name, 'Nama komunitas'),
          if (type != 'family') ...[
            const SizedBox(height: 10),
            _field(_district, 'Kecamatan'),
            const SizedBox(height: 10),
            _field(_village, 'Desa / kelurahan'),
          ],
          if (type == 'rt') ...[
            const SizedBox(height: 10),
            _field(_rt, 'Nomor RT'),
          ],
          if (type == 'rw') ...[
            const SizedBox(height: 10),
            _field(_rw, 'Nomor RW'),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _roster,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Daftar NIK warga (opsional)',
              hintText: 'NIK,Nama — satu warga per baris',
              helperText: 'Isi NIK warga yang boleh langsung bergabung. NIK harus 16 digit.',
              filled: true,
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: saving ? null : _create,
            child: Text(saving ? 'Membuat…' : 'Buat komunitas'),
          ),
          if (result != null)
            Padding(
              padding: const EdgeInsets.only(top: 15),
              child: ApiDataCard(data: result!, title: 'Kode undangan'),
            ),
        ],
      ),
    ),
  );
  Widget _field(TextEditingController c, String label) => TextField(
    controller: c,
    decoration: InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
    ),
  );
  Future<void> _create() async {
    setState(() => saving = true);
    final body = <String, dynamic>{'name': _name.text.trim(), 'type': type};
    if (type != 'family') {
      body['district'] = _district.text.trim();
      body['village'] = _village.text.trim();
    }
    if (type == 'rt') body['rt'] = _rt.text.trim();
    if (type == 'rw') body['rw'] = _rw.text.trim();
    final roster = _roster.text
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .map((line) {
          final parts = line.trim().split(',');
          return <String, String>{
            'nik': parts.first.trim(),
            if (parts.length > 1 &&
                parts.sublist(1).join(',').trim().isNotEmpty)
              'name': parts.sublist(1).join(',').trim(),
          };
        })
        .toList();
    if (roster.isNotEmpty) body['roster'] = roster;
    try {
      await ApiClient().post('/communities', body, authenticated: true);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}
