import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../widgets/brand_mark.dart';
import 'auth_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Spacer(),
            const Center(child: BrandMark(size: 88)),
            const SizedBox(height: 20),
            const Text(
              'JAGARA',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 30,
                letterSpacing: 1.6,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Jaga raga. Jaga warga.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 15,
                height: 1.4,
              ),
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.danger, height: 1.4),
                ),
              ),
            const Spacer(),
            FilledButton(
              onPressed: () =>
                  _open(context, const AuthScreen(register: false)),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: const Text('Masuk'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => _open(context, const AuthScreen(register: true)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: const Text('Daftar'),
            ),
          ],
        ),
      ),
    ),
  );

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}
