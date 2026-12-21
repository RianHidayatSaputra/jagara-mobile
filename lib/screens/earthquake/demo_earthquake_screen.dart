import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/location_service.dart';
import '../../services/notification_service.dart';
import '../../utils/notice.dart';
import '../../widgets/bottom_safe_body.dart';
import '../safety/safety_confirmation_screen.dart';

class DemoEarthquakeScreen extends StatefulWidget {
  const DemoEarthquakeScreen({super.key});
  @override
  State<DemoEarthquakeScreen> createState() => _DemoEarthquakeScreenState();
}

class _DemoEarthquakeScreenState extends State<DemoEarthquakeScreen> {
  Map<String, dynamic>? status;
  bool loading = true;
  bool sending = false;
  String mode = 'near_me';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final result = await ApiClient().get('/demo/status');
      if (mounted) setState(() => status = ApiClient.dataOf(result));
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _trigger() async {
    setState(() => sending = true);
    try {
      await LocationService.instance.updateServer();
      final response = await ApiClient().post('/demo/earthquakes', {
        'mode': mode,
      }, authenticated: true);
      final data = ApiClient.dataOf(response) ?? response;
      if (mounted) {
        showNotice(context, 'Simulasi gempa dibuat khusus untuk akun ini.');
      }
      final rawEvent = data['earthquake'];
      final event = rawEvent is Map
          ? Map<String, dynamic>.from(rawEvent)
          : data;
      if (event['id'] != null || event['earthquake_event_id'] != null) {
        await NotificationService.instance.showEarthquakeAlert(
          data: {
            ...event,
            'type': 'earthquake_alert',
            'earthquake_event_id':
                '${event['earthquake_event_id'] ?? event['id']}',
          },
          title: 'Peringatan gempa demo',
          body:
              '${event['region'] ?? 'Simulasi dekat lokasi Anda'} • M${event['magnitude'] ?? '-'}',
        );
      }
      if (mounted &&
          (event['id'] != null || event['earthquake_event_id'] != null)) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SafetyConfirmationScreen(event: event),
          ),
        );
      }
    } on LocationServiceException catch (e) {
      if (mounted) showNotice(context, e.message);
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Demo gempa')),
    body: BottomSafeBody(
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                if (status?['enabled'] == true) ...[
                  DropdownButtonFormField<String>(
                    initialValue: mode,
                    decoration: const InputDecoration(
                      labelText: 'Mode simulasi',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'near_me',
                        child: Text('Gempa dekat saya'),
                      ),
                      DropdownMenuItem(
                        value: 'clone_latest',
                        child: Text('Salin gempa terakhir'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => mode = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: sending ? null : _trigger,
                    icon: const Icon(Icons.science_outlined),
                    label: Text(
                      sending ? 'Membuat simulasi…' : 'Buat gempa simulasi',
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Simulasi hanya untuk akun ini dan bukan alert BMKG sungguhan. Pusat gempa demo digeser sekitar 15 km dari lokasi HP, jadi koordinatnya tidak sama dengan titik Anda berdiri.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(top: 14),
                    child: Text('Mode demo tidak aktif pada server ini.'),
                  ),
              ],
            ),
    ),
  );
}
