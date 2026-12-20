import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../community/community_join_screen.dart';
import 'auth_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Spacer(),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.forest,
                borderRadius: BorderRadius.circular(21),
              ),
              child: const Icon(
                Icons.health_and_safety_rounded,
                color: Colors.white,
                size: 35,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'JAGARA',
              style: TextStyle(
                fontSize: 32,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Jaga Kesehatan dan Kebugaran Raga',
              style: TextStyle(color: Colors.black54),
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  message!,
                  style: const TextStyle(color: Color(0xFFB5222C)),
                ),
              ),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF064B3C), Color(0xFF16A875)],
                ),
                borderRadius: BorderRadius.circular(25),
              ),
              child: const Text(
                'Jaga raga.\nJaga warga.\nSiap saat darurat.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 27,
                  height: 1.25,
                  fontWeight: FontWeight.w800,
                ),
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
              child: const Text('Daftar mandiri'),
            ),
            TextButton.icon(
              onPressed: () => _open(context, const CommunityJoinScreen()),
              icon: const Icon(Icons.groups_rounded),
              label: const Text('Daftar atau gabung komunitas'),
            ),
          ],
        ),
      ),
    ),
  );

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}
