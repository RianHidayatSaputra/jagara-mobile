import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../utils/notice.dart';
import '../../widgets/bottom_safe_body.dart';

class PasswordScreen extends StatefulWidget {
  const PasswordScreen({super.key});
  @override
  State<PasswordScreen> createState() => _PasswordScreenState();
}

class _PasswordScreenState extends State<PasswordScreen> {
  final current = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool saving = false;
  @override
  void dispose() {
    current.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ganti password')),
    body: BottomSafeBody(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _field(current, 'Password saat ini'),
          const SizedBox(height: 12),
          _field(password, 'Password baru'),
          const SizedBox(height: 12),
          _field(confirmation, 'Ulangi password baru'),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: saving ? null : _save,
            child: Text(saving ? 'Menyimpan…' : 'Simpan password'),
          ),
        ],
      ),
    ),
  );
  Widget _field(TextEditingController c, String label) => TextField(
    controller: c,
    obscureText: true,
    decoration: InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
    ),
  );
  Future<void> _save() async {
    setState(() => saving = true);
    try {
      await ApiClient().put('/auth/password', {
        'current_password': current.text,
        'password': password.text,
        'password_confirmation': confirmation.text,
      });
      if (mounted) {
        showNotice(context, 'Password berhasil diperbarui.');
        Navigator.pop(context);
      }
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }
}
