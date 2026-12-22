import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../screens/account/account_screen.dart';
import '../screens/emergency/emergency_screen.dart';
import '../screens/health/health_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/monitor/monitor_screen.dart';
import '../screens/safety/safety_confirmation_screen.dart';
import '../screens/auth/welcome_screen.dart';
import '../theme/app_colors.dart';

class JagaraShell extends StatefulWidget {
  const JagaraShell({super.key});

  @override
  State<JagaraShell> createState() => _JagaraShellState();
}

class _JagaraShellState extends State<JagaraShell> with WidgetsBindingObserver {
  int selectedIndex = 0;
  late final List<Widget> _pages = [
    HomeScreen(onOpenHealth: _showHealth),
    const MonitorScreen(),
    const EmergencyScreen(),
    const HealthScreen(),
    const AccountScreen(),
  ];
  late final StreamSubscription<Map<String, dynamic>> _notificationSubscription;
  late final StreamSubscription<void> _sessionSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificationSubscription = NotificationService.instance.openedNotifications
        .listen(_openNotificationDestination);
    _sessionSubscription = ApiClient.sessionExpired.stream.listen((_) {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (_) => false,
      );
    });
    final initial = NotificationService.instance.takeInitialNotification();
    if (initial != null) _openNotificationDestination(initial);
    unawaited(NotificationService.instance.registerDevice());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationSubscription.cancel();
    _sessionSubscription.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshLocation();
      unawaited(NotificationService.instance.registerDevice());
    }
  }

  Future<void> _refreshLocation() async {
    if (!await ApiClient().hasToken()) return;
    try {
      await LocationService.instance.updateServer();
    } on LocationServiceException {
      // App remains usable if location is disabled or permission is declined.
    } on ApiException {
      // The next resume retries the latest location update.
    }
  }

  void _openNotificationDestination(Map<String, dynamic> data) {
    final type = data['type']?.toString() ?? '';
    setState(() => selectedIndex = type.startsWith('check_in') ? 1 : 0);
    if (type == 'earthquake_alert' && data['earthquake_event_id'] != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => SafetyConfirmationScreen(event: data),
          ),
        );
      });
    }
  }

  void _showHealth() => setState(() => selectedIndex = 3);

  static const _destinations = [
    NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Beranda'),
    NavigationDestination(icon: Icon(Icons.favorite_rounded), label: 'Pantau'),
    NavigationDestination(icon: Icon(Icons.sos_rounded), label: 'Darurat'),
    NavigationDestination(icon: Icon(Icons.air_rounded), label: 'Sehat'),
    NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Akun'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: IndexedStack(index: selectedIndex, children: _pages),
    ),
    bottomNavigationBar: NavigationBar(
      height: 72,
      selectedIndex: selectedIndex,
      backgroundColor: Colors.white,
      indicatorColor: AppColors.mint,
      onDestinationSelected: (index) => setState(() => selectedIndex = index),
      destinations: _destinations,
    ),
  );
}
