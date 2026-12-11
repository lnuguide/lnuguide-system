import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../../../core/live/guidance_profile_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../student/presentation/student_profile_page.dart';

class LiveGuidanceProfilePage extends StatefulWidget {
  const LiveGuidanceProfilePage({super.key});

  @override
  State<LiveGuidanceProfilePage> createState() =>
      _LiveGuidanceProfilePageState();
}

class _LiveGuidanceProfilePageState extends State<LiveGuidanceProfilePage> {
  late final _user = LiveSession.user!;
  late final _profile = GuidanceProfileRepository.instance.watch(_user.uid);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: LnuShellScope.hidesAppBar(context)
        ? null
        : AppBar(title: const Text('Guidance profile')),
    body: StreamBuilder<GuidanceProfile?>(
      stream: _profile,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Could not load your profile. Reopen this page to retry.',
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final profile = snapshot.data;
        return LnuPageLayout(
          maxWidth: 1100,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (MediaQuery.sizeOf(context).width >= 700) ...[
                Text(
                  'My profile',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 20),
              ],
              _ProfileHeader(
                profile: profile,
                email: _user.email,
                onEdit: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _EditGuidanceProfile(initial: profile),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 720 ? 2 : 1;
                  final cardWidth =
                      (constraints.maxWidth - (columns - 1) * 16) / columns;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      SizedBox(
                        width: cardWidth,
                        child: _ProfileSection(
                          title: 'Personal information',
                          subtitle: 'Your contact and identification details',
                          icon: Icons.person_outline_rounded,
                          details: [
                            (
                              Icons.person_outline_rounded,
                              'Full name',
                              profile?.fullName ?? '',
                            ),
                            (
                              Icons.badge_outlined,
                              'Employee ID',
                              profile?.employeeId ?? '',
                            ),
                            (Icons.mail_outline_rounded, 'Email', _user.email),
                            (
                              Icons.phone_outlined,
                              'Contact number',
                              profile?.contactNumber ?? '',
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        child: _ProfileSection(
                          title: 'Office & account',
                          subtitle: 'Your role and account details',
                          icon: Icons.work_outline_rounded,
                          details: [
                            (
                              Icons.apartment_rounded,
                              'Department/Office',
                              'Guidance Office',
                            ),
                            (
                              Icons.verified_user_outlined,
                              'Role',
                              'Guidance Personnel',
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Employee ID is provided by you and is not independently verified.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: context.palette.muted),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.profile,
    required this.email,
    required this.onEdit,
  });
  final GuidanceProfile? profile;
  final String email;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = profile?.fullName.trim() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [AppColors.darkMaroon, AppColors.primary],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 450;
          final identity = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _ProfileAvatar(
                encoded: profile?.photoBase64 ?? '',
                name: name,
                radius: compact ? 30 : 38,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GUIDANCE OFFICE',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white70,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      name.isEmpty ? 'Set up your profile' : name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
          final button = OutlinedButton.icon(
            onPressed: onEdit,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white70),
            ),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit profile'),
          );
          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [identity, const SizedBox(height: 18), button],
            );
          }
          return Row(
            children: [
              Expanded(child: identity),
              const SizedBox(width: 16),
              button,
            ],
          );
        },
      ),
    );
  }
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.details,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final List<(IconData, String, String)> details;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: palette.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final (icon, label, value) in details)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 19, color: palette.muted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: palette.muted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          value.trim().isEmpty ? 'Not provided' : value,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _EditGuidanceProfile extends StatefulWidget {
  const _EditGuidanceProfile({required this.initial});
  final GuidanceProfile? initial;

  @override
  State<_EditGuidanceProfile> createState() => _EditGuidanceProfileState();
}

class _EditGuidanceProfileState extends State<_EditGuidanceProfile> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.fullName);
  late final _employee = TextEditingController(
    text: widget.initial?.employeeId,
  );
  late final _phone = TextEditingController(
    text: widget.initial?.contactNumber,
  );
  late String _photo = widget.initial?.photoBase64 ?? '';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _employee.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final Uint8List? bytes = await StudentProfilePage.photoPicker();
    if (bytes == null || !mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      setState(() => _error = 'Choose an image smaller than 5 MB.');
      return;
    }
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      setState(() => _error = 'The selected image could not be read.');
      return;
    }
    final resized = decoded.width > 400 || decoded.height > 400
        ? img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? 400 : null,
            height: decoded.height > decoded.width ? 400 : null,
          )
        : decoded;
    final photo = base64Encode(img.encodeJpg(resized, quality: 75));
    if (photo.length > 300000) {
      setState(
        () => _error = 'The selected image is too large. Choose another image.',
      );
      return;
    }
    setState(() {
      _photo = photo;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await GuidanceProfileRepository.instance.save(
        LiveSession.user!.uid,
        GuidanceProfile(
          fullName: _name.text.trim(),
          employeeId: _employee.text.trim(),
          contactNumber: _phone.text.trim(),
          position: widget.initial?.position ?? '',
          photoBase64: _photo,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      debugPrint('Guidance profile save failed: $error');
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
    appBar: AppBar(title: const Text('Edit guidance profile')),
    body: LnuPageLayout(
      maxWidth: 720,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Update your details',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Your changes are saved to your account.',
              style: TextStyle(color: context.palette.muted),
            ),
            const SizedBox(height: 20),
            LnuCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Profile picture',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  _ProfileAvatar(encoded: _photo, name: _name.text, radius: 40),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _pickPhoto,
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Choose profile picture'),
                      ),
                      if (_photo.isNotEmpty)
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => setState(() => _photo = ''),
                          child: const Text('Remove picture'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            LnuCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Personal information',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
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
                    controller: _employee,
                    maxLength: 100,
                    decoration: const InputDecoration(labelText: 'Employee ID'),
                  ),
                  TextFormField(
                    controller: _phone,
                    maxLength: 20,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Contact number',
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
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

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({
    required this.encoded,
    required this.name,
    required this.radius,
  });
  final String encoded;
  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    Uint8List? bytes;
    try {
      if (encoded.isNotEmpty) bytes = base64Decode(encoded);
    } on FormatException catch (error) {
      debugPrint('Invalid guidance profile picture: $error');
      return const Text(
        'Profile picture could not be displayed.',
        style: TextStyle(color: AppColors.darkText),
      );
    }
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return Semantics(
      label: bytes == null ? 'Profile initials' : 'Profile picture',
      child: CircleAvatar(
        radius: radius,
        backgroundColor: Colors.white,
        child: bytes == null
            ? Text(
                initials.isEmpty ? '?' : initials,
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: radius * .65,
                  fontWeight: FontWeight.w700,
                ),
              )
            : ClipOval(
                child: Image.memory(
                  bytes,
                  width: radius * 2,
                  height: radius * 2,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) {
                    debugPrint('Invalid guidance profile picture: $error');
                    return const Text(
                      'Profile picture could not be displayed.',
                    );
                  },
                ),
              ),
      ),
    );
  }
}
