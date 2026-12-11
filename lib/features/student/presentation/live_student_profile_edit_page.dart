import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/live/live_session.dart';
import '../../../shared/widgets/lnu_page_layout.dart';

class LiveStudentProfileEditPage extends StatefulWidget {
  const LiveStudentProfileEditPage({super.key});
  @override
  State<LiveStudentProfileEditPage> createState() =>
      _LiveStudentProfileEditPageState();
}

class _LiveStudentProfileEditPageState
    extends State<LiveStudentProfileEditPage> {
  final _key = GlobalKey<FormState>();
  late final _record = LiveSession.roster.value.single;
  late final _name = TextEditingController(text: _record.fullName);
  late final _phone = TextEditingController(text: _record.contactNumber);
  late final _address = TextEditingController(text: _record.homeAddress);
  late DateTime? _birth = _record.dateOfBirth;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_key.currentState!.validate()) return;
    if (_birth == null) {
      setState(() => _error = 'Select your date of birth.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await FirebaseFirestore.instance
          .collection('students')
          .doc(_record.uid)
          .update({
            'fullName': _name.text.trim(),
            'contactNumber': _phone.text.trim(),
            'homeAddress': _address.text.trim(),
            'dateOfBirth': Timestamp.fromDate(
              DateTime.utc(_birth!.year, _birth!.month, _birth!.day),
            ),
            'updatedAt': FieldValue.serverTimestamp(),
          });
      if (mounted) Navigator.of(context).pop();
    } on FirebaseException catch (error) {
      debugPrint('Student profile update failed: $error');
      if (mounted) {
        setState(
          () => _error = 'Could not save your profile. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit profile')),
    body: LnuPageLayout(
      maxWidth: 700,
      child: Form(
        key: _key,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Your enrollment verification and academic details remain unchanged.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Full name'),
              validator: (value) => (value ?? '').trim().length < 2
                  ? 'Enter your full name.'
                  : null,
            ),
            TextFormField(
              controller: _phone,
              maxLength: 20,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Contact number'),
              validator: (value) =>
                  (value ?? '').replaceAll(RegExp(r'\D'), '').length < 7
                  ? 'Enter a valid contact number.'
                  : null,
            ),
            TextFormField(
              controller: _address,
              maxLength: 500,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Home address'),
            ),
            TextButton.icon(
              icon: const Icon(Icons.calendar_today),
              label: Text(
                _birth == null
                    ? 'Select date of birth'
                    : 'Date of birth: ${_birth!.toString().substring(0, 10)}',
              ),
              onPressed: _saving
                  ? null
                  : () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate:
                            _birth ?? DateTime(DateTime.now().year - 18),
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null && mounted) {
                        setState(() => _birth = picked);
                      }
                    },
            ),
            for (final (label, value) in [
              ('Student ID', _record.studentId),
              ('Email', _record.email),
              ('College', _record.college),
              ('Program', _record.program),
              ('Year level', _record.yearLabel),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                subtitle: Text(value),
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save changes'),
            ),
          ],
        ),
      ),
    ),
  );
}
