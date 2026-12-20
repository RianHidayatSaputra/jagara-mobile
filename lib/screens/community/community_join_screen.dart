import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../utils/notice.dart';
import '../auth/auth_screen.dart';

class CommunityJoinScreen extends StatefulWidget {
  const CommunityJoinScreen({super.key});
  @override
  State<CommunityJoinScreen> createState() => _CommunityJoinScreenState();
}

class _CommunityJoinScreenState extends State<CommunityJoinScreen> {
  final _api = ApiClient();
  final _code = TextEditingController();
  final _nik = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _checking = false;
  bool _previewed = false;
  Map<String, dynamic> _preview = const {};

  @override
  void dispose() {
    _code.dispose();
    _nik.dispose();
    _name.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gabung komunitas')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Masukkan kode undangan dan NIK untuk memeriksa komunitas.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 16),
        _field(_code, 'Kode komunitas'),
        const SizedBox(height: 10),
        _field(_nik, 'NIK 16 digit', type: TextInputType.number, maxLength: 16),
        FilledButton(
          onPressed: _checking ? null : _previewJoin,
          child: const Text('Periksa kode'),
        ),
        if (_previewed) ...[
          const SizedBox(height: 14),
          Card(
            color: Colors.white,
            child: ListTile(
              leading: const Icon(Icons.groups_rounded),
              title: Text(
                (_preview['community_name'] ??
                        _preview['name'] ??
                        'Komunitas ditemukan')
                    .toString(),
              ),
              subtitle: Text(
                (_preview['nik_listed'] == true)
                    ? 'NIK tercatat di roster komunitas.'
                    : 'NIK belum tercatat; pengajuan perlu persetujuan pengelola.',
              ),
            ),
          ),
          const SizedBox(height: 14),
          _field(_name, 'Nama lengkap'),
          const SizedBox(height: 10),
          _field(_phone, 'Nomor HP', type: TextInputType.phone),
          const SizedBox(height: 10),
          _field(_password, 'Password', obscure: true),
          const SizedBox(height: 10),
          _field(_confirm, 'Ulangi password', obscure: true),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _checking ? null : _register,
            child: const Text('Daftar melalui komunitas'),
          ),
        ],
      ],
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? type,
    bool obscure = false,
    int? maxLength,
  }) => TextField(
    controller: controller,
    keyboardType: type,
    obscureText: obscure,
    maxLength: maxLength,
    decoration: InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );

  Future<void> _previewJoin() async {
    setState(() => _checking = true);
    try {
      final result = await _api.post('/communities/preview-join', {
        'code': _code.text.trim(),
        'nik': _nik.text.trim(),
      });
      setState(() {
        _preview = ApiClient.dataOf(result) ?? result;
        _previewed = true;
      });
    } on ApiException catch (error) {
      if (mounted) showNotice(context, error.message);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _register() async {
    if (_password.text != _confirm.text) {
      showNotice(context, 'Konfirmasi password belum sama.');
      return;
    }
    setState(() => _checking = true);
    try {
      final result = await _api.post('/communities/register', {
        'code': _code.text.trim(),
        'nik': _nik.text.trim(),
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'password': _password.text,
        'password_confirmation': _confirm.text,
      });
      final data = ApiClient.dataOf(result) ?? result;
      final pending =
          data['pending_approval'] == true ||
          data['status'] == 'pending_approval';
      if (pending) {
        if (mounted) {
          await showDialog<void>(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text('Menunggu persetujuan'),
              content: const Text(
                'Pengajuan bergabung sedang menunggu persetujuan pengelola komunitas. Setelah disetujui, masuk kembali untuk melanjutkan verifikasi nomor HP.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Mengerti'),
                ),
              ],
            ),
          );
        }
        if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
        return;
      }
      if (data['otp_sent'] == false) {
        await _api.post('/auth/otp/send', {
          'phone': _phone.text.trim(),
          'purpose': 'register',
        });
      }
      if (mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OtpScreen(phone: _phone.text.trim()),
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) showNotice(context, error.message);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }
}
