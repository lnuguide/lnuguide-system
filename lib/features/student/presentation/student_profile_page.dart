import '../../../core/live/live_session.dart';
import 'live_student_profile_edit_page.dart';

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/enrollment_verification_data.dart';
import '../../../demo/student_dashboard_data.dart';
import '../../../shared/widgets/lnu_verification_badge.dart';
import '../../settings/presentation/settings_page.dart';
import 'enrollment_verification_page.dart';
import '../../../shared/widgets/lnu_button.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../../shared/widgets/lnu_text_field.dart';

class StudentProfilePage extends StatelessWidget {
  const StudentProfilePage({super.key, this.onEditVisibilityChanged});

  final ValueChanged<bool>? onEditVisibilityChanged;

  // Replaceable so tests can skip the native file dialog.
  static Future<Uint8List?> Function() photoPicker = _pickImageBytes;

  static Future<Uint8List?> _pickImageBytes() async {
    final file = await FilePicker.pickFile(type: FileType.image);
    return file?.readAsBytes();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: 'Back to dashboard',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Symbols.arrow_back_rounded),
              ),
              title: const Text('Profile'),
            ),
      body: ValueListenableBuilder<DemoStudentProfile>(
        valueListenable: StudentDashboardDemoData.profileNotifier,
        builder: (context, profile, _) => LnuPageLayout(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (MediaQuery.sizeOf(context).width >= 700) ...[
                const LnuSectionHeader(title: 'Your profile'),
                const SizedBox(height: 16),
              ],
              if (!LiveSession.isLive) ...[
                const Text(
                  'Fictional demo details. Changes are not saved to an account.',
                ),
                const SizedBox(height: 16),
              ],
              LnuCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        StudentAvatar(profile: profile, radius: 32),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            profile.fullName,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Profile completion',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Semantics(
                        label:
                            'Profile completion ${(profile.completion * 100).round()} percent',
                        child: LinearProgressIndicator(
                          value: profile.completion,
                          minHeight: 8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${(profile.completion * 100).round()}% complete',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: context.palette.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              LnuCard(
                child: Column(
                  children: [
                    _ProfileRow(
                      icon: Symbols.badge_rounded,
                      label: 'Student ID',
                      value: profile.studentId,
                    ),
                    _ProfileRow(
                      icon: Symbols.school_rounded,
                      label: 'Year level',
                      value: profile.yearLevel,
                    ),
                    _ProfileRow(
                      icon: Symbols.menu_book_rounded,
                      label: 'Program',
                      value: profile.program,
                    ),
                    if (LiveSession.isLive &&
                        LiveSession.roster.value.isNotEmpty)
                      _ProfileRow(
                        icon: Symbols.account_balance_rounded,
                        label: 'College',
                        value: LiveSession.roster.value.first.college,
                      ),
                    _ProfileRow(
                      icon: Symbols.mail_rounded,
                      label: 'Email',
                      value: profile.email,
                    ),
                    _ProfileRow(
                      icon: Symbols.phone_rounded,
                      label: 'Contact number',
                      value: profile.contactNumber,
                    ),
                    _ProfileRow(
                      icon: Symbols.home_rounded,
                      label: 'Home address',
                      value: profile.homeAddress,
                    ),
                    _ProfileRow(
                      icon: Symbols.cake_rounded,
                      label: 'Date of birth',
                      value: DemoStudentProfile.formatDate(profile.dateOfBirth),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ValueListenableBuilder<Map<String, EnrollmentRequest>>(
                valueListenable: EnrollmentVerificationDemoData.requests,
                builder: (context, _, _) => LnuCard(
                  child: Row(
                    children: [
                      const Icon(Symbols.verified_user_rounded),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Enrollment verification',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 6),
                            LnuVerificationBadge(
                              status: EnrollmentVerificationDemoData.forStudent(
                                EnrollmentVerificationDemoData.currentStudentId,
                              ).status,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      LnuButton(
                        label: 'Open',
                        variant: LnuButtonVariant.secondary,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (context) =>
                                const EnrollmentVerificationPage(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Builder(
                builder: (context) {
                  final showMenu =
                      LnuShellScope.hidesAppBar(context) &&
                      MediaQuery.sizeOf(context).width < 700;
                  void openEdit() {
                    onEditVisibilityChanged?.call(true);
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute<void>(
                            builder: (context) => LiveSession.isLive
                                ? const LiveStudentProfileEditPage()
                                : const StudentProfileFormPage(),
                          ),
                        )
                        .whenComplete(
                          () => onEditVisibilityChanged?.call(false),
                        );
                  }

                  if (!showMenu) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: LnuButton(
                        label: 'Edit profile',
                        icon: Symbols.edit_rounded,
                        onPressed: openEdit,
                      ),
                    );
                  }
                  // The phone header no longer has the profile menu, so the
                  // three actions share one row.
                  const compact = EdgeInsets.symmetric(horizontal: 8);
                  return Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(padding: compact),
                            onPressed: openEdit,
                            icon: const Icon(Symbols.edit_rounded, size: 18),
                            label: const FittedBox(child: Text('Edit profile')),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: compact,
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) => const SettingsPage(),
                            ),
                          ),
                          icon: const Icon(Symbols.settings_rounded, size: 18),
                          label: const FittedBox(child: Text('Settings')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: compact,
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: () => LiveSession.isLive
                              ? LiveSession.signOut(context)
                              : Navigator.of(
                                  context,
                                  rootNavigator: true,
                                ).maybePop(),
                          icon: const Icon(Symbols.logout_rounded, size: 18),
                          label: FittedBox(
                            child: Text(
                              LiveSession.isLive ? 'Sign out' : 'Exit demo',
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StudentAvatar extends StatelessWidget {
  const StudentAvatar({
    super.key,
    required this.profile,
    required this.radius,
    this.letterStyle,
  });

  final DemoStudentProfile profile;
  final double radius;
  final TextStyle? letterStyle;

  @override
  Widget build(BuildContext context) {
    final photo = profile.photoBytes;
    return Semantics(
      label: photo == null ? 'Profile initial' : 'Profile picture',
      child: CircleAvatar(
        radius: radius,
        backgroundColor: context.palette.primary.withValues(alpha: 0.1),
        foregroundImage: photo == null ? null : MemoryImage(photo),
        child: Text(
          profile.firstName.isEmpty ? '?' : profile.firstName.substring(0, 1),
          style:
              letterStyle ??
              TextStyle(
                color: context.palette.primary,
                fontSize: radius * 0.8,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: context.palette.primary, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: context.palette.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? 'Not provided' : value,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Used for both the first-time setup preview and editing the profile.
class StudentProfileFormPage extends StatefulWidget {
  const StudentProfileFormPage({super.key, this.isFirstTimeSetup = false});

  final bool isFirstTimeSetup;

  @override
  State<StudentProfileFormPage> createState() => _StudentProfileFormPageState();
}

class _StudentProfileFormPageState extends State<StudentProfileFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _studentId;
  late final TextEditingController _program;
  late final TextEditingController _email;
  late final TextEditingController _contact;
  late final TextEditingController _address;
  String? _yearLevel;
  DateTime? _dateOfBirth;
  Uint8List? _photoBytes;
  String? _photoError;
  bool _dobMissing = false;

  @override
  void initState() {
    super.initState();
    final start = widget.isFirstTimeSetup
        ? null
        : StudentDashboardDemoData.profile;
    _name = TextEditingController(text: start?.fullName);
    _studentId = TextEditingController(text: start?.studentId);
    _program = TextEditingController(text: start?.program);
    _email = TextEditingController(text: start?.email);
    _contact = TextEditingController(text: start?.contactNumber);
    _address = TextEditingController(text: start?.homeAddress);
    _yearLevel = start?.yearLevel;
    _dateOfBirth = start?.dateOfBirth;
    _photoBytes = start?.photoBytes;
  }

  @override
  void dispose() {
    _name.dispose();
    _studentId.dispose();
    _program.dispose();
    _email.dispose();
    _contact.dispose();
    _address.dispose();
    super.dispose();
  }

  static const _maxPhotoBytes = 5 * 1024 * 1024;

  Future<void> _choosePhoto() async {
    final bytes = await StudentProfilePage.photoPicker();
    if (bytes == null || !mounted) return;
    setState(() {
      if (bytes.length > _maxPhotoBytes) {
        _photoError = 'Choose an image smaller than 5 MB.';
      } else {
        _photoError = null;
        _photoBytes = bytes;
      }
    });
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(now.year - 18),
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: 'Select date of birth',
    );
    if (picked != null) {
      setState(() {
        _dateOfBirth = picked;
        _dobMissing = false;
      });
    }
  }

  String? _required(String? value, String message) =>
      (value ?? '').trim().isEmpty ? message : null;

  String? _validateEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'Enter your email address.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _validateContact(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    return digits.length < 7 ? 'Enter a valid contact number.' : null;
  }

  void _save() {
    final formValid = _formKey.currentState!.validate();
    if (_dateOfBirth == null) setState(() => _dobMissing = true);
    if (!formValid || _dateOfBirth == null) return;

    StudentDashboardDemoData.profileNotifier.value =
        DemoStudentProfile.fromForm(
          fullName: _name.text,
          studentId: _studentId.text,
          yearLevel: _yearLevel!,
          program: _program.text,
          email: _email.text,
          contactNumber: _contact.text,
          homeAddress: _address.text,
          dateOfBirth: _dateOfBirth,
          photoBytes: _photoBytes,
        );

    if (widget.isFirstTimeSetup) {
      Navigator.of(context).pop(true);
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Profile changes saved for this demo session. Nothing was sent or stored.',
        ),
      ),
    );
  }

  Widget _buildPhotoPicker(BuildContext context) {
    final preview = DemoStudentProfile(
      firstName: _name.text.trim().isEmpty ? '?' : _name.text.trim(),
      fullName: _name.text,
      program: '',
      yearLevel: '',
      studentId: '',
      email: '',
      contactNumber: '',
      homeAddress: '',
      photoBytes: _photoBytes,
    );
    return Column(
      children: [
        StudentAvatar(profile: preview, radius: 48),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            LnuButton(
              label: _photoBytes == null ? 'Upload photo' : 'Change photo',
              variant: LnuButtonVariant.secondary,
              icon: Symbols.photo_camera_rounded,
              onPressed: _choosePhoto,
            ),
            if (_photoBytes != null)
              LnuButton(
                label: 'Remove',
                variant: LnuButtonVariant.text,
                onPressed: () => setState(() => _photoBytes = null),
              ),
          ],
        ),
        if (_photoError != null) ...[
          const SizedBox(height: 8),
          Text(
            _photoError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          'Stays on this device screen only. Not uploaded anywhere.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: context.palette.muted),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSetup = widget.isFirstTimeSetup;

    return Scaffold(
      appBar: AppBar(
        title: Text(isSetup ? 'Set up your profile' : 'Edit profile'),
      ),
      body: LnuPageLayout(
        maxWidth: 640,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (MediaQuery.sizeOf(context).width >= 700)
                LnuSectionHeader(
                  title: isSetup ? 'Tell us about you' : 'Update your details',
                ),
              Text(
                isSetup
                    ? 'Demo preview: no account is created and nothing is saved.'
                    : 'Demo only. Changes are not saved to any account.',
              ),
              const SizedBox(height: 20),
              _buildPhotoPicker(context),
              const SizedBox(height: 24),
              LnuTextField(
                controller: _name,
                label: 'Full name',
                prefixIcon: Symbols.person_rounded,
                onChanged: (_) => setState(() {}),
                validator: (value) => _required(value, 'Enter your full name.'),
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _studentId,
                label: 'Student ID',
                prefixIcon: Symbols.badge_rounded,
                validator: (value) =>
                    _required(value, 'Enter your student ID.'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _yearLevel,
                decoration: const InputDecoration(
                  labelText: 'Year level',
                  prefixIcon: Icon(Symbols.school_rounded),
                ),
                items: [
                  for (final level in DemoStudentProfile.yearLevels)
                    DropdownMenuItem(value: level, child: Text(level)),
                ],
                onChanged: (value) => setState(() => _yearLevel = value),
                validator: (value) =>
                    value == null ? 'Select your year level.' : null,
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _program,
                label: 'Program',
                prefixIcon: Symbols.menu_book_rounded,
                validator: (value) => _required(value, 'Enter your program.'),
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _email,
                label: 'Email',
                prefixIcon: Symbols.mail_rounded,
                keyboardType: TextInputType.emailAddress,
                validator: _validateEmail,
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _contact,
                label: 'Contact number',
                prefixIcon: Symbols.phone_rounded,
                keyboardType: TextInputType.phone,
                validator: _validateContact,
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _address,
                label: 'Home address',
                prefixIcon: Symbols.home_rounded,
                maxLines: 2,
                keyboardType: TextInputType.streetAddress,
                validator: (value) =>
                    _required(value, 'Enter your home address.'),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _pickDateOfBirth,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Date of birth',
                    prefixIcon: const Icon(Symbols.cake_rounded),
                    suffixIcon: const Icon(Symbols.calendar_today_rounded),
                    errorText: _dobMissing
                        ? 'Select your date of birth.'
                        : null,
                  ),
                  child: Text(
                    _dateOfBirth == null
                        ? 'Select a date'
                        : DemoStudentProfile.formatDate(_dateOfBirth),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              LnuButton(
                label: isSetup ? 'Continue to demo dashboard' : 'Save changes',
                expand: true,
                onPressed: _save,
              ),
              const SizedBox(height: 8),
              LnuButton(
                label: 'Cancel',
                variant: LnuButtonVariant.text,
                expand: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
