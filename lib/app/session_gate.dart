import 'package:flutter/material.dart';
import '../screens/auth/welcome_screen.dart';
import '../screens/auth/auth_screen.dart';
import '../services/api_client.dart';
import 'jagara_shell.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late Future<bool> _session = _checkSession();
  final _api = ApiClient();
  String? otpPhone;
  String? startupMessage;

  Future<bool> _checkSession() async {
    if (!await _api.hasToken()) return false;
    try {
      await _api.get('/auth/me');
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 401) await _api.clearToken();
      final data = error.body['data'] as Map<String, dynamic>? ?? error.body;
      if (error.statusCode == 403 && data['otp_required'] == true) {
        otpPhone = data['phone']?.toString();
      } else if (error.statusCode == 403) {
        startupMessage = error.message;
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _session,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Tidak dapat memeriksa sesi.'),
                TextButton(
                  onPressed: () => setState(() => _session = _checkSession()),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        );
      }
      if (snapshot.data == true) return const JagaraShell();
      if (otpPhone != null) return OtpScreen(phone: otpPhone!);
      return WelcomeScreen(message: startupMessage);
    },
  );
}
