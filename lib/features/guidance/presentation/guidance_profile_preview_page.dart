import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/guidance_dashboard_data.dart';
import '../../../shared/widgets/lnu_button.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../../shared/widgets/lnu_text_field.dart';
import '../../student/presentation/student_profile_page.dart';

class GuidanceProfilePreviewPage extends StatelessWidget {
  const GuidanceProfilePreviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: 'Back to dashboard',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              ),
              title: const Text('Profile'),
            ),
      body: ValueListenableBuilder<DemoGuidanceProfile>(
        valueListenable: GuidanceDashboardDemoData.profileNotifier,
        builder: (context, profile, _) => LnuPageLayout(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LnuCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GuidanceAvatar(profile: profile, radius: 32),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.fullName,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(profile.role),
                            ],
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
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _ProfileDetail(
                      icon: Icons.badge_outlined,
                      label: 'Full name',
                      value: profile.fullName,
                    ),
                    const Divider(height: 1, indent: 56),
                    _ProfileDetail(
                      icon: Icons.work_outline,
                      label: 'Role',
                      value: profile.role,
                    ),
                    const Divider(height: 1, indent: 56),
                    _ProfileDetail(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: profile.email,
                    ),
                    const Divider(height: 1, indent: 56),
                    _ProfileDetail(
                      icon: Icons.phone_outlined,
                      label: 'Contact number',
                      value: profile.contactNumber,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: LnuButton(
                  label: 'Edit profile',
                  icon: Icons.edit_outlined,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (context) => const GuidanceProfileFormPage(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GuidanceAvatar extends StatelessWidget {
  const GuidanceAvatar({
    super.key,
    required this.profile,
    required this.radius,
  });

  final DemoGuidanceProfile profile;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final photo = profile.photoBytes;
    return Semantics(
      label: photo == null ? 'Profile initials' : 'Profile picture',
      child: CircleAvatar(
        radius: radius,
        backgroundColor: context.palette.primary.withValues(alpha: 0.1),
        foregroundImage: photo == null ? null : MemoryImage(photo),
        child: Text(
          profile.initials,
          style: TextStyle(
            color: context.palette.primary,
            fontSize: radius * 0.6,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class GuidanceProfileFormPage extends StatefulWidget {
  const GuidanceProfileFormPage({super.key});

  @override
  State<GuidanceProfileFormPage> createState() =>
      _GuidanceProfileFormPageState();
}

class _GuidanceProfileFormPageState extends State<GuidanceProfileFormPage> {
  static const _maxPhotoBytes = 5 * 1024 * 1024;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _role;
  late final TextEditingController _email;
  late final TextEditingController _contact;
  Uint8List? _photoBytes;
  String? _photoError;

  @override
  void initState() {
    super.initState();
    final start = GuidanceDashboardDemoData.profile;
    _name = TextEditingController(text: start.fullName);
    _role = TextEditingController(text: start.role);
    _email = TextEditingController(text: start.email);
    _contact = TextEditingController(text: start.contactNumber);
    _photoBytes = start.photoBytes;
  }

  @override
  void dispose() {
    _name.dispose();
    _role.dispose();
    _email.dispose();
    _contact.dispose();
    super.dispose();
  }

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
    if (!_formKey.currentState!.validate()) return;

    GuidanceDashboardDemoData.profileNotifier.value = DemoGuidanceProfile(
      fullName: _name.text.trim(),
      role: _role.text.trim(),
      email: _email.text.trim(),
      contactNumber: _contact.text.trim(),
      photoBytes: _photoBytes,
    );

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
    final preview = DemoGuidanceProfile(
      fullName: _name.text,
      role: '',
      email: '',
      contactNumber: '',
      photoBytes: _photoBytes,
    );
    return Column(
      children: [
        GuidanceAvatar(profile: preview, radius: 48),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            LnuButton(
              label: _photoBytes == null ? 'Upload photo' : 'Change photo',
              variant: LnuButtonVariant.secondary,
              icon: Icons.photo_camera_outlined,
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
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: LnuPageLayout(
        maxWidth: 640,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (MediaQuery.sizeOf(context).width >= 700) ...[
                const LnuSectionHeader(title: 'Update your details'),
                const SizedBox(height: 20),
              ],
              _buildPhotoPicker(context),
              const SizedBox(height: 24),
              LnuTextField(
                controller: _name,
                label: 'Full name',
                prefixIcon: Icons.person_outline,
                onChanged: (_) => setState(() {}),
                validator: (value) => _required(value, 'Enter your full name.'),
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _role,
                label: 'Role',
                prefixIcon: Icons.work_outline,
                readOnly: true,
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _email,
                label: 'Email',
                prefixIcon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                validator: _validateEmail,
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _contact,
                label: 'Contact number',
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: _validateContact,
              ),
              const SizedBox(height: 24),
              LnuButton(label: 'Save changes', expand: true, onPressed: _save),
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

class _ProfileDetail extends StatelessWidget {
  const _ProfileDetail({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: context.palette.primary),
      title: Text(label, style: Theme.of(context).textTheme.bodySmall),
      subtitle: Text(value, style: Theme.of(context).textTheme.bodyLarge),
    );
  }
}
