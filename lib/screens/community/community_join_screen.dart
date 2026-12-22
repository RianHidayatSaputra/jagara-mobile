import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/bottom_safe_body.dart';
import '../../widgets/brand_mark.dart';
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
    appBar: AppBar(),
    body: BottomSafeBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: BrandMark(size: 44),
          ),
          const SizedBox(height: 20),
          const Text(
            'Gabung komunitas',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Masukkan kode undangan dan NIK untuk memeriksa komunitas.',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 28),
          AppTextField(
            controller: _code,
            label: 'Kode komunitas',
            icon: Icons.vpn_key_outlined,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _nik,
            label: 'NIK 16 digit',
            icon: Icons.badge_outlined,
            keyboardType: TextInputType.number,
            maxLength: 16,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _checking ? null : _previewJoin,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: _checking && !_previewed
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Periksa kode'),
          ),
          if (_previewed) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.groups_outlined, color: AppColors.forest),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (_preview['community_name'] ??
                                  _preview['name'] ??
                                  'Komunitas ditemukan')
                              .toString(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          (_preview['nik_listed'] == true)
                              ? 'NIK Anda sudah terdaftar di komunitas ini.'
                              : 'NIK belum tercatat; pengajuan perlu persetujuan pengelola.',
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            AppTextField(
              controller: _name,
              label: 'Nama lengkap',
              icon: Icons.person_outline,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _phone,
              label: 'Nomor HP',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _password,
              label: 'Password',
              icon: Icons.lock_outline,
              obscure: true,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _confirm,
              label: 'Ulangi password',
              icon: Icons.lock_outline,
              obscure: true,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _checking ? null : _register,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: _checking
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Daftar melalui komunitas'),
            ),
          ],
        ],
      ),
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
