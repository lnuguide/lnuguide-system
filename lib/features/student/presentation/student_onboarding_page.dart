import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/live/auth_service.dart';
import '../../../core/live/student_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lnu_button.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_text_field.dart';

class StudentOnboardingPage extends StatefulWidget {
  const StudentOnboardingPage({
    super.key,
    required this.user,
    this.existing,
    this.onCancel,
    this.onSignOut,
    this.onSaved,
  });

  final AppUser user;
  final StudentRecord? existing;
  final VoidCallback? onCancel;
  final VoidCallback? onSignOut;
  final VoidCallback? onSaved;

  @override
  State<StudentOnboardingPage> createState() => _StudentOnboardingPageState();
}

class _StudentOnboardingPageState extends State<StudentOnboardingPage> {
  final _formKey = GlobalKey<FormState>();
  late final _studentId = TextEditingController(
    text: widget.existing?.studentId,
  );
  late final _fullName = TextEditingController(text: widget.existing?.fullName);
  late final _contact = TextEditingController(
    text: widget.existing?.contactNumber,
  );
  late final _email = TextEditingController(text: widget.user.email);
  late final _college = TextEditingController(text: widget.existing?.college);
  late final _program = TextEditingController(text: widget.existing?.program);
  late int? _yearLevel = widget.existing?.yearLevel;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _studentId.dispose();
    _fullName.dispose();
    _contact.dispose();
    _email.dispose();
    _college.dispose();
    _program.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await StudentRepository.instance.saveProfile(
        widget.user,
        StudentProfileInput(
          studentId: _studentId.text.trim(),
          fullName: _fullName.text.trim(),
          contactNumber: _contact.text.trim(),
          college: _college.text.trim(),
          program: _program.text.trim(),
          yearLevel: _yearLevel!,
        ),
        previousStudentId: widget.existing?.studentId,
      );
      if (mounted) widget.onSaved?.call();
    } on StudentRepositoryException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? value, String label) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Enter your $label.';
    if (text.length < 2 || text.length > 100) {
      return 'Use 2–100 characters.';
    }
    return null;
  }

  Widget _pair(Widget first, Widget second) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 560) {
        return Column(children: [first, const SizedBox(height: 16), second]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: first),
          const SizedBox(width: 16),
          Expanded(child: second),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final editing = widget.existing != null;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.onCancel == null
            ? null
            : IconButton(
                tooltip: 'Back',
                onPressed: _saving ? null : widget.onCancel,
                icon: const Icon(Symbols.arrow_back_rounded),
              ),
        title: editing ? const Text('Edit your information') : null,
        actions: [
          if (widget.onSignOut != null)
            TextButton.icon(
              onPressed: _saving ? null : widget.onSignOut,
              icon: const Icon(Symbols.logout_rounded),
              label: const Text('Sign out'),
            ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 850),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WelcomeBanner(editing: editing),
                  const SizedBox(height: 20),
                  LnuCard(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _SectionHeading(
                            icon: Symbols.person_rounded,
                            title: 'Personal details',
                            subtitle:
                                'Use the details on your enrollment document.',
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Please ensure that all academic and personal information matches the details indicated on your official Student Load or enrollment document.',
                          ),
                          const SizedBox(height: 20),
                          _pair(
                            LnuTextField(
                              controller: _fullName,
                              label: 'Full name',
                              helper: 'e.g., Juan Miguel Santos Dela Cruz (First Name, Middle Name, Last Name).',
                              prefixIcon: Symbols.person_rounded,
                              validator: (v) => _required(v, 'full name'),
                            ),
                            LnuTextField(
                              controller: _studentId,
                              label: 'Student ID',
                              helper: 'e.g., 23-9076-592.',
                              prefixIcon: Symbols.badge_rounded,
                              validator: (v) {
                                final id = v?.trim() ?? '';
                                if (id.isEmpty) return 'Enter your Student ID.';
                                if (!RegExp(r'^[A-Za-z0-9-]{3,30}$')
                                    .hasMatch(id)) {
                                  return 'Use 3–30 letters, numbers or dashes.';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(height: 16),
                          _pair(
                            LnuTextField(
                              controller: _email,
                              label: 'Email',
                              helper: 'Use your verified Gmail address.',
                              prefixIcon: Symbols.mail_rounded,
                              readOnly: true,
                            ),
                            LnuTextField(
                              controller: _contact,
                              label: 'Contact number',
                              helper: 'e.g., 09123456789.',
                              prefixIcon: Symbols.call_rounded,
                              keyboardType: TextInputType.phone,
                              validator: (v) {
                                final text = v?.trim() ?? '';
                                final digits = text.replaceAll(
                                  RegExp(r'\D'),
                                  '',
                                );
                                return digits.length < 7 || text.length > 20
                                    ? 'Enter a valid contact number (up to 20 characters).'
                                    : null;
                              },
                            ),
                          ),
                          const SizedBox(height: 24),
                          Divider(color: context.palette.border),
                          const SizedBox(height: 20),
                          _SectionHeading(
                            icon: Symbols.school_rounded,
                            title: 'Academic details',
                            subtitle: 'Enter your college and program as shown on your document.',
                          ),
                          const SizedBox(height: 20),
                          _pair(
                            LnuTextField(
                              controller: _college,
                              label: 'College',
                              hint: 'Enter your college',
                              helper: 'e.g., College of Information and Computing Studies.',
                              maxLines: 2,
                              prefixIcon: Symbols.apartment_rounded,
                              validator: (v) => _required(v, 'college'),
                            ),
                            LnuTextField(
                              controller: _program,
                              label: 'Program',
                              helper: 'e.g., Bachelor of Science in Information Technology.',
                              maxLines: 2,
                              prefixIcon: Symbols.school_rounded,
                              validator: (v) => _required(v, 'program'),
                            ),
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<int>(
                            initialValue: _yearLevel,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Year level',
                              prefixIcon: Icon(Symbols.layers_rounded),
                              helperText: 'Select your current year level as indicated on your Student Load.',
                              helperMaxLines: 5,
                            ),
                            items: [
                              for (var i = 0; i < yearLevelLabels.length; i++)
                                DropdownMenuItem(
                                  value: i + 1,
                                  child: Text(yearLevelLabels[i]),
                                ),
                            ],
                            onChanged: (v) => setState(() => _yearLevel = v),
                            validator: (v) =>
                                v == null ? 'Select your year level.' : null,
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 16),
                            Text(
                              _error!,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ],
                          const SizedBox(height: 24),
                          LnuButton(
                            label: editing ? 'Save changes' : 'Continue',
                            icon: Symbols.arrow_forward_rounded,
                            expand: true,
                            isLoading: _saving,
                            onPressed: _save,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            editing
                                ? 'You can resubmit your enrollment document after saving.'
                                : 'Next: upload your Student Load for Guidance review.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: context.palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.editing});
  final bool editing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.darkMaroon, AppColors.primary],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              editing
                  ? 'UPDATE YOUR INFORMATION'
                  : 'STEP 1 OF 2 · STUDENT SETUP',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 11,
                letterSpacing: .6,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            editing ? 'Update your details' : 'Let’s get to know you',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Complete your student profile, then submit your Student Load for review by Guidance.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: context.palette.primary.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: context.palette.primary),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.palette.muted),
            ),
          ],
        ),
      ),
    ],
  );
}
