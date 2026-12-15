import 'package:flutter/material.dart';

import '../services/activity_log.dart';
import '../services/auth_service.dart';
import '../services/school_brand.dart';
import '../theme.dart';
import '../widgets/school_brand_widgets.dart';

/// The school's name, logo and contact details. The school admin edits their own school here;
/// the owner opens the same form from a school's page.
class SchoolProfileForm extends StatefulWidget {
  const SchoolProfileForm({super.key, required this.schoolId, this.onSaved});
  final String schoolId;
  final VoidCallback? onSaved;

  @override
  State<SchoolProfileForm> createState() => _SchoolProfileFormState();
}

class _SchoolProfileFormState extends State<SchoolProfileForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _email = TextEditingController();
  String _logo = '';
  bool _loaded = false;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = (await AuthService.db.collection('schools').doc(widget.schoolId).get()).data() ?? {};
      _name.text = '${d['name'] ?? ''}';
      _phone.text = '${d['phone'] ?? ''}';
      _address.text = '${d['address'] ?? ''}';
      _email.text = '${d['contactEmail'] ?? ''}';
      _logo = '${d['logo'] ?? ''}';
    } catch (e) {
      _error = AuthService.friendly(e);
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await SchoolBrand.save(widget.schoolId,
          name: _name.text, phone: _phone.text, address: _address.text, contactEmail: _email.text, logoBase64: _logo);
      ActivityLog.log('Updated the school profile');
      _info = 'Saved. The new name and logo now show in every app of this school.';
      widget.onSaved?.call();
    } on ArgumentError catch (e) {
      _error = '${e.message}';
    } catch (e) {
      _error = AuthService.friendly(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LogoField(value: _logo, onChanged: (v) => setState(() => _logo = v)),
        const SizedBox(height: 12),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'School name', prefixIcon: Icon(Icons.school_outlined))),
        const SizedBox(height: 10),
        TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Office phone', prefixIcon: Icon(Icons.phone_outlined))),
        const SizedBox(height: 10),
        TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Office email', prefixIcon: Icon(Icons.mail_outline))),
        const SizedBox(height: 10),
        TextField(
            controller: _address,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Address', prefixIcon: Icon(Icons.location_on_outlined))),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: const TextStyle(color: AppColors.danger))),
        if (_info != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_info!, style: const TextStyle(color: AppColors.success))),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _busy ? null : _save,
          icon: _busy
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.save_outlined),
          label: const Text('Save'),
        ),
      ],
    );
  }
}

/// The school admin's "School profile" page.
class SchoolProfilePage extends StatelessWidget {
  const SchoolProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final schoolId = AuthService.profile?.schoolId;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Text('School profile', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.navy)),
        const SizedBox(height: 4),
        const Text("Your school's name and logo appear at the top of the admin, teacher, parent, student and bus driver apps.",
            style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: schoolId == null ? const Text('No school.') : SchoolProfileForm(schoolId: schoolId),
          ),
        ),
      ],
    );
  }
}

/// The owner edits any school's name, logo and details.
Future<void> showSchoolProfileDialog(BuildContext context, String schoolId) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('School name and logo'),
        content: SizedBox(width: 420, child: SingleChildScrollView(child: SchoolProfileForm(schoolId: schoolId))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );

/// A round logo (or first letter) for lists.
class SchoolAvatar extends StatelessWidget {
  const SchoolAvatar({super.key, required this.school, this.radius = 20});
  final Map<String, dynamic> school;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final bytes = SchoolBrand.decode('${school['logo'] ?? ''}');
    final name = '${school['name'] ?? ''}';
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.tealSoft,
      backgroundImage: bytes == null ? null : MemoryImage(bytes),
      child: bytes != null
          ? null
          : Text(name.isEmpty ? '?' : name.substring(0, 1),
              style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700)),
    );
  }
}
