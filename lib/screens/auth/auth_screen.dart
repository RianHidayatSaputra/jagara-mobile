import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/jagara_shell.dart';
import '../../services/api_client.dart';
import '../../services/location_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/bottom_safe_body.dart';
import '../../widgets/brand_mark.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.register});
  final bool register;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _api = ApiClient();
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: BottomSafeBody(
      child: AutofillGroup(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: BrandMark(size: 44),
            ),
            const SizedBox(height: 20),
            Text(
              widget.register ? 'Buat akun' : 'Masuk',
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.register
                  ? 'OTP dikirim lewat WhatsApp.'
                  : 'Masuk dengan nomor HP.',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 28),
            if (widget.register) ...[
              AppTextField(
                controller: _name,
                label: 'Nama lengkap',
                icon: Icons.person_outline,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
              ),
              const SizedBox(height: 12),
            ],
            AppTextField(
              controller: _phone,
              label: 'Nomor HP',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.telephoneNumber],
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _password,
              label: 'Password',
              icon: Icons.lock_outline,
              obscure: true,
              textInputAction: widget.register
                  ? TextInputAction.next
                  : TextInputAction.done,
              autofillHints: [
                widget.register
                    ? AutofillHints.newPassword
                    : AutofillHints.password,
              ],
              onSubmitted: widget.register ? null : (_) => _submit(),
            ),
            if (widget.register) ...[
              const SizedBox(height: 12),
              AppTextField(
                controller: _confirmPassword,
                label: 'Ulangi password',
                icon: Icons.lock_outline,
                obscure: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                onSubmitted: (_) => _submit(),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Password minimal 8 karakter.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _loading ? null : _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(widget.register ? 'Daftar' : 'Masuk'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _loading ? null : _switchMode,
              child: Text(
                widget.register
                    ? 'Sudah punya akun? Masuk'
                    : 'Belum punya akun? Daftar',
              ),
            ),
          ],
        ),
      ),
    ),
  );

  void _switchMode() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => AuthScreen(register: !widget.register)),
    );
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      if (widget.register) {
        if (_password.text != _confirmPassword.text) {
          showNotice(context, 'Konfirmasi password belum sama.');
          return;
        }
        final result = await _api.post('/auth/register', {
          'name': _name.text.trim(),
          'phone': _phone.text.trim(),
          'password': _password.text,
          'password_confirmation': _confirmPassword.text,
        });
        final data = result['data'] as Map<String, dynamic>? ?? result;
        final token =
            data['access_token']?.toString() ?? data['token']?.toString();
        if (token != null) {
          await _completeSession(token);
          return;
        }
        if (data['otp_sent'] == false) {
          await _api.post('/auth/otp/send', {
            'phone': _phone.text.trim(),
            'purpose': 'register',
          });
        }
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OtpScreen(phone: _phone.text.trim()),
          ),
        );
      } else {
        final result = await _api.post('/auth/login', {
          'phone': _phone.text.trim(),
          'password': _password.text,
          'device_name': 'JAGARA Android',
        });
        final data = result['data'] as Map<String, dynamic>? ?? result;
        final token = data['token']?.toString();
        if (token == null) {
          throw const ApiException(
            'Token login tidak ditemukan pada respons API.',
            200,
          );
        }
        await _completeSession(token);
      }
    } on ApiException catch (error) {
      final data = error.body['data'] as Map<String, dynamic>? ?? error.body;
      if (!widget.register &&
          error.statusCode == 403 &&
          data['otp_required'] == true &&
          mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OtpScreen(
              phone: data['phone']?.toString() ?? _phone.text.trim(),
            ),
          ),
        );
      } else if (mounted) {
        showNotice(context, error.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _completeSession(String token) async {
    await _api.saveToken(token);
    await NotificationService.instance.registerDevice();
    try {
      await LocationService.instance.updateServer();
    } on LocationServiceException {
      // Location is optional when the user declines the permission prompt.
    } on ApiException {
      // The user can retry location upload from the home screen.
    }
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const JagaraShell()),
        (_) => false,
      );
    }
  }
}

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.phone});
  final String phone;
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  final _api = ApiClient();
  bool _loading = false;

  @override
  void dispose() {
    _code.dispose();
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
            'Verifikasi nomor HP',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Kode dikirim ke ${widget.phone}.',
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 28),
          AppTextField(
            controller: _code,
            label: 'Kode OTP',
            icon: Icons.pin_outlined,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            onSubmitted: (_) => _verify(),
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _loading ? null : _verify,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Verifikasi'),
          ),
          TextButton(
            onPressed: _loading ? null : _resend,
            child: const Text('Kirim ulang kode'),
          ),
        ],
      ),
    ),
  );

  Future<void> _verify() async {
    setState(() => _loading = true);
    try {
      final result = await _api.post('/auth/otp/verify', {
        'phone': widget.phone,
        'code': _code.text.trim(),
        'purpose': 'register',
      });
      final data = result['data'] as Map<String, dynamic>? ?? result;
      final token = data['access_token']?.toString();
      if (token == null) {
        throw const ApiException(
          'Token verifikasi tidak ditemukan pada respons API.',
          200,
        );
      }
      await _api.saveToken(token);
      await NotificationService.instance.registerDevice();
      try {
        await LocationService.instance.updateServer();
      } on LocationServiceException {
        // Location is optional when the user declines the permission prompt.
      } on ApiException {
        // The user can retry location upload from the home screen.
      }
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const JagaraShell()),
          (_) => false,
        );
      }
    } on ApiException catch (error) {
      if (mounted) showNotice(context, error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    try {
      await _api.post('/auth/otp/send', {
        'phone': widget.phone,
        'purpose': 'register',
      });
      if (mounted) {
        showNotice(context, 'Kode OTP dikirim ulang melalui WhatsApp.');
      }
    } on ApiException catch (error) {
      if (mounted) showNotice(context, error.message);
    }
  }
}
