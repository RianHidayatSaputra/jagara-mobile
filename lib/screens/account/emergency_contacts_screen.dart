import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../theme/app_colors.dart';
import '../../utils/notice.dart';
import '../../widgets/bottom_safe_body.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({super.key});
  @override
  State<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  List<dynamic> contacts = const [];
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await ApiClient().get('/emergency-contacts');
      if (mounted) setState(() => contacts = ApiClient.listOf(result));
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Kontak darurat gagal dimuat.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _add() async {
    final form = _ContactForm();
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ContactDialog(form: form),
    );
    if (saved != true) return;
    try {
      await ApiClient().post('/auth/otp/send', {
        'phone': form.phone.text.trim(),
        'purpose': 'emergency_contact',
      });
      if (!mounted) return;
      final code = TextEditingController();
      final otpOk = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Verifikasi kontak'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Masukkan OTP WhatsApp yang dikirim ke ${form.phone.text}.'),
              TextField(
                controller: code,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(labelText: 'Kode OTP'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Verifikasi'),
            ),
          ],
        ),
      );
      if (otpOk != true) {
        code.dispose();
        return;
      }
      final verification = await ApiClient().post('/auth/otp/verify', {
        'phone': form.phone.text.trim(),
        'code': code.text.trim(),
        'purpose': 'emergency_contact',
      });
      code.dispose();
      final data = ApiClient.dataOf(verification) ?? verification;
      final token = data['verification_token']?.toString();
      if (token == null) {
        throw const ApiException(
          'Token verifikasi kontak tidak ditemukan.',
          200,
        );
      }
      await ApiClient().post(
        '/emergency-contacts',
        form.payload()..['verification_token'] = token,
        authenticated: true,
      );
      if (mounted) showNotice(context, 'Kontak darurat berhasil ditambahkan.');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      form.dispose();
    }
  }

  Future<void> _edit(Map<String, dynamic> contact) async {
    final form = _ContactForm.from(contact);
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ContactDialog(form: form),
    );
    if (saved != true) {
      form.dispose();
      return;
    }
    try {
      await ApiClient().put(
        '/emergency-contacts/${contact['id']}',
        form.payload(),
        authenticated: true,
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    } finally {
      form.dispose();
    }
  }

  Future<void> _delete(Map<String, dynamic> contact) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus kontak?'),
        content: Text(
          'Hapus ${contact['name'] ?? 'kontak ini'} dari kontak darurat?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ApiClient().delete('/emergency-contacts/${contact['id']}');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showNotice(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final validContacts = contacts.whereType<Map<String, dynamic>>().toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Kontak darurat',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Tambah kontak',
            onPressed: _add,
            icon: const Icon(Icons.person_add_alt_1_rounded),
          ),
          const SizedBox(width: 5),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: AppColors.forest,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah kontak'),
      ),
      body: BottomSafeBody(
        child: RefreshIndicator(
          color: AppColors.forest,
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
            children: [
              _ContactsHero(count: validContacts.length),
              const SizedBox(height: 19),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Daftar kontak',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (!loading && error == null && validContacts.isNotEmpty)
                    Text(
                      '${validContacts.length} tersimpan',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (loading)
                const _ContactsLoading()
              else if (error != null)
                _ContactsMessage(
                  icon: Icons.cloud_off_rounded,
                  color: const Color(0xFFE36B51),
                  title: 'Kontak belum dapat dimuat',
                  message: error!,
                  action: 'Coba lagi',
                  onPressed: _load,
                )
              else if (validContacts.isEmpty)
                _ContactsMessage(
                  icon: Icons.people_alt_outlined,
                  color: const Color(0xFF7668D7),
                  title: 'Belum ada kontak darurat',
                  message:
                      'Tambahkan orang yang dapat dihubungi saat Anda membutuhkan bantuan.',
                  action: 'Tambah kontak',
                  onPressed: _add,
                )
              else
                for (var index = 0; index < validContacts.length; index++)
                  _ContactCard(
                    key: ValueKey(validContacts[index]['id'] ?? index),
                    contact: validContacts[index],
                    index: index,
                    onEdit: () => _edit(validContacts[index]),
                    onDelete: () => _delete(validContacts[index]),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactsHero extends StatelessWidget {
  const _ContactsHero({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF5149B8), Color(0xFF7968D8), Color(0xFFAA7BD7)],
      ),
      borderRadius: BorderRadius.circular(25),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF6655C8).withValues(alpha: .18),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .17),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'JARINGAN PENDUKUNG',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 11),
              const Text(
                'Orang dekat siap membantu.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$count kontak tersimpan',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .88),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: .75, end: 1),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutBack,
          builder: (context, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Container(
            width: 65,
            height: 65,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .17),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .32)),
            ),
            child: const Icon(
              Icons.diversity_3_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    super.key,
    required this.contact,
    required this.index,
    required this.onEdit,
    required this.onDelete,
  });
  final Map<String, dynamic> contact;
  final int index;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    const colors = [
      Color(0xFF4F76D9),
      Color(0xFF158768),
      Color(0xFF9A68CB),
      Color(0xFFE18B48),
    ];
    final color = colors[index % colors.length];
    final name = (contact['name'] ?? 'Kontak').toString();
    final phone = (contact['phone'] ?? 'Nomor tidak tersedia').toString();
    final relationship = (contact['relationship'] ?? '').toString();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 330 + (index.clamp(0, 5).toInt() * 60)),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - progress)),
          child: child,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 11),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF153C2E).withValues(alpha: .045),
              blurRadius: 13,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
                    style: TextStyle(
                      color: color,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (relationship.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          relationship,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Ubah kontak',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 19),
                ),
                IconButton(
                  tooltip: 'Hapus kontak',
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFD65B61),
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F8F6),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                children: [
                  Icon(Icons.phone_rounded, color: color, size: 17),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      phone,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (contact['is_primary'] == true)
                    const _ContactTag(text: 'Utama', color: Color(0xFF158768)),
                ],
              ),
            ),
            const SizedBox(height: 9),
            Wrap(
              spacing: 7,
              runSpacing: 6,
              children: [
                if (contact['notify_on_sos'] != false)
                  const _ContactTag(
                    text: 'Notifikasi SOS',
                    color: Color(0xFFD85C63),
                  ),
                if (contact['notify_on_need_help'] != false)
                  const _ContactTag(
                    text: 'Butuh bantuan',
                    color: Color(0xFF7668D7),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactTag extends StatelessWidget {
  const _ContactTag({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w800),
    ),
  );
}

class _ContactsMessage extends StatelessWidget {
  const _ContactsMessage({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    required this.action,
    required this.onPressed,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Icon(icon, color: color, size: 27),
        ),
        const SizedBox(height: 11),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
        ),
        const SizedBox(height: 5),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.black54,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.arrow_forward_rounded, size: 17),
          label: Text(action),
          style: FilledButton.styleFrom(backgroundColor: color),
        ),
      ],
    ),
  );
}

class _ContactsLoading extends StatelessWidget {
  const _ContactsLoading();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var index = 0; index < 2; index++)
        Container(
          height: 112,
          margin: const EdgeInsets.only(bottom: 11),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Center(
            child: index == 0
                ? const CircularProgressIndicator()
                : const Text(
                    'Menyiapkan daftar kontak…',
                    style: TextStyle(color: Colors.black54),
                  ),
          ),
        ),
    ],
  );
}

class _ContactForm {
  _ContactForm();
  _ContactForm.from(Map<String, dynamic> value) {
    name.text = '${value['name'] ?? ''}';
    phone.text = '${value['phone'] ?? ''}';
    relationship.text = '${value['relationship'] ?? ''}';
    primary = value['is_primary'] == true;
    notifySos = value['notify_on_sos'] != false;
    notifyHelp = value['notify_on_need_help'] != false;
  }
  final name = TextEditingController();
  final phone = TextEditingController();
  final relationship = TextEditingController();
  bool primary = false;
  bool notifySos = true;
  bool notifyHelp = true;
  Map<String, dynamic> payload() => {
    'name': name.text.trim(),
    'phone': phone.text.trim(),
    'relationship': relationship.text.trim(),
    'is_primary': primary,
    'notify_on_sos': notifySos,
    'notify_on_need_help': notifyHelp,
  };
  void dispose() {
    name.dispose();
    phone.dispose();
    relationship.dispose();
  }
}

class _ContactDialog extends StatefulWidget {
  const _ContactDialog({required this.form});
  final _ContactForm form;
  @override
  State<_ContactDialog> createState() => _ContactDialogState();
}

class _ContactDialogState extends State<_ContactDialog> {
  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: AppColors.background,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    title: const Row(
      children: [
        CircleAvatar(
          backgroundColor: Color(0xFFECE9FF),
          child: Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF665BC6)),
        ),
        SizedBox(width: 11),
        Expanded(
          child: Text(
            'Kontak darurat',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: widget.form.name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nama',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: widget.form.phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Nomor HP',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: widget.form.relationship,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Hubungan',
              prefixIcon: Icon(Icons.diversity_1_outlined),
            ),
          ),
          const SizedBox(height: 14),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Pengaturan notifikasi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
          const SizedBox(height: 7),
          SwitchListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
            tileColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            value: widget.form.primary,
            onChanged: (v) => setState(() => widget.form.primary = v),
            title: const Text('Kontak utama', style: TextStyle(fontSize: 13)),
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
            tileColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            value: widget.form.notifySos,
            onChanged: (v) => setState(() => widget.form.notifySos = v),
            title: const Text('Notifikasi SOS', style: TextStyle(fontSize: 13)),
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
            tileColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            value: widget.form.notifyHelp,
            onChanged: (v) => setState(() => widget.form.notifyHelp = v),
            title: const Text(
              'Notifikasi butuh bantuan',
              style: TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Batal'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.forest),
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Lanjutkan'),
      ),
    ],
  );
}
