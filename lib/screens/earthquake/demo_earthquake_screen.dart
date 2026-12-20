import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../utils/notice.dart';
import '../../widgets/api_data_card.dart';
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
      final response = await ApiClient().post('/demo/earthquakes', {
        'mode': mode,
      }, authenticated: true);
      final data = ApiClient.dataOf(response) ?? response;
      if (mounted) {
        showNotice(context, 'Simulasi gempa dibuat khusus untuk akun ini.');
      }
      final event = data['earthquake'] is Map<String, dynamic>
          ? data['earthquake'] as Map<String, dynamic>
          : data;
      if (mounted &&
          (event['id'] != null || event['earthquake_event_id'] != null)) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SafetyConfirmationScreen(event: event),
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Demo gempa')),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(18),
            children: [
              if (status != null)
                ApiDataCard(data: status!, title: 'Status mode demo'),
              if (status?['enabled'] == true) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: mode,
                  decoration: const InputDecoration(labelText: 'Mode simulasi'),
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
                  'Simulasi hanya untuk akun ini dan bukan alert BMKG sungguhan.',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 14),
                  child: Text('Mode demo tidak aktif pada server ini.'),
                ),
            ],
          ),
  );
}
