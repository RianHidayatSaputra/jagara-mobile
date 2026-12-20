import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/location_service.dart';
import '../../services/notification_service.dart';
import '../../utils/notice.dart';
import '../../app/jagara_shell.dart';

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
    appBar: AppBar(
      title: Text(widget.register ? 'Daftar JAGARA' : 'Masuk JAGARA'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'Jaga raga. Jaga warga.',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 7),
        const Text(
          'Gunakan nomor HP. OTP dikirim melalui WhatsApp.',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 24),
        if (widget.register)
          _field(_name, 'Nama lengkap', Icons.person_outline),
        if (widget.register) const SizedBox(height: 12),
        _field(
          _phone,
          'Nomor HP',
          Icons.phone_outlined,
          type: TextInputType.phone,
        ),
        const SizedBox(height: 12),
        _field(_password, 'Password', Icons.lock_outline, obscure: true),
        if (widget.register) ...[
          const SizedBox(height: 12),
          _field(
            _confirmPassword,
            'Ulangi password',
            Icons.lock_reset_rounded,
            obscure: true,
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const CircularProgressIndicator()
              : Text(widget.register ? 'Daftar dan verifikasi OTP' : 'Masuk'),
        ),
        if (widget.register)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Password minimal 8 karakter.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ),
      ],
    ),
  );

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

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool obscure = false,
    TextInputType? type,
  }) => TextField(
    controller: controller,
    obscureText: obscure,
    keyboardType: type,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),
    ),
  );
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
    appBar: AppBar(title: const Text('Verifikasi nomor HP')),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Text(
          'Masukkan kode OTP',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'Kode 6 digit dikirim melalui WhatsApp ke ${widget.phone}.',
          style: const TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: 'Kode OTP',
            prefixIcon: Icon(Icons.password_rounded),
            filled: true,
            fillColor: Colors.white,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _loading ? null : _verify,
          child: _loading
              ? const CircularProgressIndicator()
              : const Text('Verifikasi'),
        ),
        TextButton(
          onPressed: _loading ? null : _resend,
          child: const Text('Kirim ulang kode'),
        ),
      ],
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
