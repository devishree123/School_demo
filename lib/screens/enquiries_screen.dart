import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';

/// Admission enquiries from the public landing page.
///
///   admissionEnquiries/{id}  { parentName, childName, classWanted, phone, email, message, createdAt }
///
/// Anyone may send one (no login needed); only the owner (super admin) reads or deletes them.
class AdmissionEnquiry {
  static final _col = AuthService.db.collection('admissionEnquiries');

  static String? check({required String parentName, required String childName, required String classWanted, required String phone, required String email, required String message}) {
    if (parentName.trim().isEmpty) return 'Please write your name.';
    if (childName.trim().isEmpty) return "Please write your child's name.";
    if (classWanted.trim().isEmpty) return 'Please write the class you are asking about.';
    final digits = phone.replaceAll(RegExp('[^0-9]'), '');
    if (digits.length < 10 || digits.length > 13) return 'Please write a phone number we can call (10 digits).';
    if (email.trim().isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) return 'That email does not look right.';
    if (parentName.trim().length > 100 || childName.trim().length > 100 || classWanted.trim().length > 40 || email.trim().length > 120) {
      return 'One of the answers is too long.';
    }
    if (message.trim().length > 1000) return 'The message is too long (1000 letters at most).';
    return null;
  }

  static Future<void> send({required String parentName, required String childName, required String classWanted, required String phone, required String email, required String message}) =>
      _col.add({
        'parentName': parentName.trim(),
        'childName': childName.trim(),
        'classWanted': classWanted.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'message': message.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
}

/// The enquiry form shown from the landing page's "Admission enquiry" buttons.
Future<void> showAdmissionEnquiry(BuildContext context) => showDialog<void>(context: context, builder: (_) => const _EnquiryDialog());

class _EnquiryDialog extends StatefulWidget {
  const _EnquiryDialog();

  @override
  State<_EnquiryDialog> createState() => _EnquiryDialogState();
}

class _EnquiryDialogState extends State<_EnquiryDialog> {
  final _parent = TextEditingController();
  final _child = TextEditingController();
  final _class = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_parent, _child, _class, _phone, _email, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    final problem = AdmissionEnquiry.check(
        parentName: _parent.text, childName: _child.text, classWanted: _class.text, phone: _phone.text, email: _email.text, message: _message.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AdmissionEnquiry.send(
          parentName: _parent.text, childName: _child.text, classWanted: _class.text, phone: _phone.text, email: _email.text, message: _message.text);
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not send. Please check your internet and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Thank you'),
        content: const Text('Your enquiry has reached the school. The office will call you soon.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      );
    }
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Admission enquiry'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: _parent, decoration: const InputDecoration(labelText: 'Your name'), textInputAction: TextInputAction.next),
              TextField(controller: _child, decoration: const InputDecoration(labelText: "Child's name"), textInputAction: TextInputAction.next),
              TextField(controller: _class, decoration: const InputDecoration(labelText: 'Class wanted (e.g. Class 6)'), textInputAction: TextInputAction.next),
              TextField(controller: _phone, decoration: const InputDecoration(labelText: 'Phone'), keyboardType: TextInputType.phone),
              TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email (optional)'), keyboardType: TextInputType.emailAddress),
              TextField(controller: _message, decoration: const InputDecoration(labelText: 'Anything else (optional)'), maxLines: 3, maxLength: 1000),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: Colors.red))),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _send, child: Text(_busy ? 'Sending...' : 'Send enquiry')),
      ],
    );
  }
}

/// Owner: every admission enquiry, newest first.
class AdmissionEnquiriesScreen extends StatelessWidget {
  const AdmissionEnquiriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Admission enquiries')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: AuthService.db.collection('admissionEnquiries').orderBy('createdAt', descending: true).limit(300).snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(AuthService.friendly(snap.error!)));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('No enquiries yet.'));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final d in docs)
                Card(
                  child: ListTile(
                    title: Text('${d.data()['childName']} · ${d.data()['classWanted']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([
                      '${d.data()['parentName']} · ${d.data()['phone']}${'${d.data()['email'] ?? ''}'.isEmpty ? '' : ' · ${d.data()['email']}'}',
                      if ('${d.data()['message'] ?? ''}'.isNotEmpty) '${d.data()['message']}',
                      if (d.data()['createdAt'] is Timestamp) (d.data()['createdAt'] as Timestamp).toDate().toLocal().toString().substring(0, 16),
                    ].join('\n')),
                    isThreeLine: true,
                    trailing: IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => d.reference.delete(),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
