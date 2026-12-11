import '../../../core/live/auth_service.dart';
import '../../../core/live/live_session.dart';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../demo/guidance_dashboard_data.dart';
import '../../../demo/student_dashboard_data.dart';
import '../../../shared/widgets/lnu_button.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../../shared/widgets/lnu_text_field.dart';
import 'live_notification_preferences.dart';

enum SettingsRole { student, guidance }

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    this.role = SettingsRole.student,
    this.settings,
  });

  final SettingsRole role;

  // Tests can pass their own settings; the app uses the shared instance.
  final AppSettings? settings;

  AppSettings get _settings => settings ?? AppSettings.instance;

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
              title: const Text('Settings'),
            ),
      body: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) => LnuPageLayout(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (MediaQuery.sizeOf(context).width >= 700) ...[
                const LnuSectionHeader(title: 'Settings'),
                const SizedBox(height: 16),
              ],
              if (!LiveSession.isLive) ...[
                const Text(
                  'Demo Mode: changes are not saved and reset when the page reloads.',
                ),
                const SizedBox(height: 16),
              ],
              _buildAccessibility(context),
              const SizedBox(height: 16),
              _buildNotifications(context),
              const SizedBox(height: 16),
              _buildPrivacy(context),
              const SizedBox(height: 16),
              _buildGeneral(context),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: LnuButton(
                  label: LiveSession.isLive
                      ? 'Reset accessibility settings'
                      : 'Reset settings to defaults',
                  variant: LnuButtonVariant.secondary,
                  icon: Symbols.restart_alt_rounded,
                  onPressed: () {
                    _settings.resetToDefaults();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          LiveSession.isLive
                              ? 'Accessibility settings were reset. Notification preferences were not changed.'
                              : 'Settings were reset to their defaults.',
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccessibility(BuildContext context) {
    return _SettingsSection(
      title: 'Accessibility',
      icon: Symbols.accessibility_new_rounded,
      children: [
        _SettingRow(
          title: 'Text size',
          subtitle: 'Makes text across the app smaller or larger.',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final size in LnuTextSize.values)
                ChoiceChip(
                  label: Text(size.label),
                  selected: _settings.textSize == size,
                  onSelected: (_) => _settings.setTextSize(size),
                ),
            ],
          ),
        ),
        SwitchListTile(
          title: const Text('High contrast mode'),
          subtitle: const Text(
            'Stronger colors and borders for easier reading.',
          ),
          value: _settings.highContrast,
          onChanged: _settings.setHighContrast,
        ),
        SwitchListTile(
          title: const Text('Larger buttons and touch targets'),
          subtitle: const Text('Gives buttons and controls more room to tap.'),
          value: _settings.largerTargets,
          onChanged: _settings.setLargerTargets,
        ),
      ],
    );
  }

  Widget _buildNotifications(BuildContext context) {
    if (LiveSession.isLive) {
      return _SettingsSection(
        title: 'Notification preferences',
        icon: Symbols.notifications_rounded,
        children: [
          LiveNotificationPreferences(
            uid: LiveSession.user!.uid,
            isGuidance: role == SettingsRole.guidance,
          ),
        ],
      );
    }
    final pushOn = _settings.pushEnabled;
    return _SettingsSection(
      title: 'Notification preferences',
      icon: Symbols.notifications_rounded,
      children: [
        SwitchListTile(
          title: const Text('Push notifications'),
          subtitle: const Text(
            'Demo only: no push notifications are sent from this preview.',
          ),
          value: pushOn,
          onChanged: _settings.setPushEnabled,
        ),
        SwitchListTile(
          title: const Text('Message notifications'),
          value: pushOn && _settings.messageAlerts,
          onChanged: pushOn ? _settings.setMessageAlerts : null,
        ),
        SwitchListTile(
          title: const Text('Announcement notifications'),
          value: pushOn && _settings.announcementAlerts,
          onChanged: pushOn ? _settings.setAnnouncementAlerts : null,
        ),
        SwitchListTile(
          title: const Text('Assessment reminders'),
          value: pushOn && _settings.assessmentReminders,
          onChanged: pushOn ? _settings.setAssessmentReminders : null,
        ),
      ],
    );
  }

  Widget _buildPrivacy(BuildContext context) {
    return _SettingsSection(
      title: 'Privacy & security',
      icon: Symbols.lock_rounded,
      children: [
        _SettingsTile(
          icon: Symbols.privacy_tip_rounded,
          title: 'Privacy notice',
          onTap: () => _showInfo(
            context,
            'Privacy notice',
            LiveSession.isLive
                ? 'Contact the Guidance Office for the current privacy notice.'
                : 'This frontend preview does not collect or transmit your information. Privacy details for a live service will be provided before backend features are enabled.',
          ),
        ),
        _SettingsTile(
          icon: Symbols.badge_rounded,
          title: 'Account information',
          onTap: () => _showAccountInfo(context),
        ),
        _SettingsTile(
          icon: Symbols.logout_rounded,
          title: 'Log out',
          subtitle: LiveSession.isLive ? null : 'Demo only',
          onTap: () => _confirmLogout(context),
        ),
      ],
    );
  }

  Widget _buildGeneral(BuildContext context) {
    return _SettingsSection(
      title: 'General',
      icon: Symbols.tune_rounded,
      children: [
        _SettingsTile(
          icon: Symbols.help_rounded,
          title: 'Help & Support',
          onTap: () => _showHelp(context),
        ),
        _SettingsTile(
          icon: Symbols.info_rounded,
          title: 'About LNUGuide',
          onTap: () => _showAbout(context),
        ),
      ],
    );
  }

  void _showInfo(BuildContext context, String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAccountInfo(BuildContext context) {
    final rows = role == SettingsRole.student
        ? _studentRows()
        : _guidanceRows();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Account information'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (label, value) in rows) ...[
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: context.palette.muted),
                ),
                Text(value, style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: 10),
              ],
              if (!LiveSession.isLive)
                Text(
                  'Fictional demo account. No real account is connected.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: context.palette.muted),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  List<(String, String)> _studentRows() {
    final profile = StudentDashboardDemoData.profile;
    return [
      ('Name', profile.fullName),
      ('Student ID', profile.studentId),
      ('Email', profile.email),
      ('Contact number', profile.contactNumber),
      ('Account type', LiveSession.isLive ? 'Student' : 'Student (Demo Mode)'),
    ];
  }

  List<(String, String)> _guidanceRows() {
    final profile = GuidanceDashboardDemoData.profile;
    return [
      ('Name', profile.fullName),
      ('Role', profile.role),
      ('Email', profile.email),
      (
        'Account type',
        LiveSession.isLive
            ? 'Guidance personnel'
            : 'Guidance personnel (Demo Mode)',
      ),
    ];
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible:
          role != SettingsRole.student ||
          MediaQuery.sizeOf(context).width < 1000,
      builder: (context) => AlertDialog(
        title: Text(LiveSession.isLive ? 'Log out' : 'Log out (demo only)'),
        content: Text(
          LiveSession.isLive
              ? 'You will be signed out of LNUGuide on this device.'
              : 'You are in Demo Mode, so there is no signed-in session to end. This only returns you to the login screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(LiveSession.isLive ? 'Log out' : 'Return to login'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      if (LiveSession.isLive) {
        navigator.popUntil((route) => route.isFirst);
        await AuthService.instance.signOut();
        return;
      }
      navigator.popUntil((route) => route.isFirst);
    }
  }

  void _showHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Help & Support'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _HelpItem(
                question: 'How do I take an assessment?',
                answer: 'Open Assessments from the dashboard and choose one. Sample questions are for UI preview only.',
              ),
              _HelpItem(
                question: 'How do I contact guidance?',
                answer: 'Use Messages for a sample conversation. Messages are not sent in Demo Mode.',
              ),
              _HelpItem(
                question: 'Is emergency reporting active?',
                answer: 'No. Emergency reporting is not active in Demo Mode. If you or someone else is in danger, contact local emergency services directly.',
              ),
              SizedBox(height: 4),
              Text(
                'Live support channels are not connected in this demo.',
                style: TextStyle(fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    _showInfo(
      context,
      'About LNUGuide',
      'LNUGuide\nVersion 1.0.0 (Demo)\n\nA hybrid guidance management system for web and mobile platforms at Lyceum-Northwestern University.\n\nThis build is a frontend demonstration. All data is fictional, and there is no authentication, messaging, AI service, or emergency reporting.',
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LnuCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              children: [
                Icon(icon, color: context.palette.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: context.palette.muted),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: context.palette.muted),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Symbols.chevron_right_rounded),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      onTap: onTap,
    );
  }
}

class _HelpItem extends StatelessWidget {
  const _HelpItem({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(answer),
        ],
      ),
    );
  }
}

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPasswords = false;
  bool _submitted = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validateNew(String? value) {
    final password = value ?? '';
    if (password.length < 8) return 'Use at least 8 characters.';
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Include at least one letter and one number.';
    }
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitted = true);
    _current.clear();
    _new.clear();
    _confirm.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to settings',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Symbols.arrow_back_rounded),
        ),
        title: const Text('Change password'),
      ),
      body: LnuPageLayout(
        maxWidth: 560,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const LnuSectionHeader(
                title: 'Change password',
                description: 'UI placeholder only. There is no account in Demo Mode, so no password is changed or stored.',
              ),
              const SizedBox(height: 20),
              LnuTextField(
                controller: _current,
                label: 'Current password',
                prefixIcon: Symbols.lock_rounded,
                obscureText: !_showPasswords,
                validator: (value) => (value ?? '').isEmpty
                    ? 'Enter your current password.'
                    : null,
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _new,
                label: 'New password',
                prefixIcon: Symbols.lock_reset_rounded,
                obscureText: !_showPasswords,
                validator: _validateNew,
              ),
              const SizedBox(height: 16),
              LnuTextField(
                controller: _confirm,
                label: 'Confirm new password',
                prefixIcon: Symbols.lock_reset_rounded,
                obscureText: !_showPasswords,
                validator: (value) =>
                    value != _new.text ? 'Passwords do not match.' : null,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Show passwords'),
                value: _showPasswords,
                onChanged: (value) =>
                    setState(() => _showPasswords = value ?? false),
              ),
              if (_submitted) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.palette.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Placeholder only: your password was not changed.',
                  ),
                ),
              ],
              const SizedBox(height: 16),
              LnuButton(
                label: 'Update password (placeholder)',
                expand: true,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
