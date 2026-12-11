import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/live/auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lnu_button.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_text_field.dart';
import 'login_showcase_panel.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _contactController = TextEditingController();
  final _otpController = TextEditingController();
  bool _showOtp = false;
  bool _sending = false;
  bool _verifying = false;
  String? _formError;
  String? _otpMessage;
  bool _otpHasError = false;
  int _cooldown = 0;
  Timer? _cooldownTimer;
  String _email = '';
  String? _selectedRole;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _contactController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startCooldown([int seconds = 60]) {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _cooldown = (_cooldown - 1).clamp(0, 3600));
      if (_cooldown == 0) timer.cancel();
    });
  }

  Future<void> _continueToOtp() async {
    if (_sending || !_formKey.currentState!.validate()) return;
    final email = _contactController.text.trim().toLowerCase();
    setState(() {
      _sending = true;
      _formError = null;
    });
    try {
      await AuthService.instance.requestOtp(email);
      if (!mounted) return;
      setState(() {
        _email = email;
        _showOtp = true;
        _otpMessage = null;
        _otpHasError = false;
        _otpController.clear();
      });
      _startCooldown();
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _formError = error.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otpController.text.trim();
    if (_verifying) return;
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() {
        _otpHasError = true;
        _otpMessage = 'Enter the 6-digit code from your email.';
      });
      return;
    }
    setState(() {
      _verifying = true;
      _otpMessage = null;
      _otpHasError = false;
    });
    try {
      await AuthService.instance.verifyOtp(
        _email,
        code,
        expectedRole: _selectedRole!,
      );
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _otpHasError = true;
        _otpMessage = error.message;
      });
    } catch (error) {
      debugPrint('Could not verify the sign-in: $error');
      if (!mounted) return;
      setState(() {
        _otpHasError = true;
        _otpMessage = 'Could not verify your account. Please try again.';
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resendOtp() async {
    if (_cooldown > 0 || _sending) return;
    setState(() {
      _sending = true;
      _otpMessage = null;
    });
    try {
      await AuthService.instance.requestOtp(_email);
      if (!mounted) return;
      setState(() {
        _otpHasError = false;
        _otpMessage = 'A new code was sent to $_maskedContact.';
      });
      _startCooldown();
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _otpHasError = true;
        _otpMessage = error.message;
      });
      if (error.retryAfter != null) _startCooldown(error.retryAfter!);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showInfoDialog(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }

  String get _maskedContact {
    final value = _email.isEmpty ? _contactController.text.trim() : _email;
    final parts = value.split('@');
    if (parts.length != 2 || parts.first.isEmpty) return value;
    final name = parts.first;
    final visible = name.length == 1 ? name : name.substring(0, 2);
    return '$visible${'*' * (name.length - visible.length)}@${parts.last}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;

            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: isWide
                    ? SizedBox(
                        height: constraints.maxHeight < 760
                            ? 760
                            : constraints.maxHeight,
                        child: _buildWideLayout(context),
                      )
                    : _buildCompactLayout(context),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildWideLayout(BuildContext context) {
    return Row(
      children: [
        const Expanded(flex: 11, child: LoginShowcasePanel()),
        Expanded(
          flex: 9,
          child: ColoredBox(
            color: context.palette.surface,
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 32,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [_buildFormPanel(context, showApk: false)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactLayout(BuildContext context) {
    return Column(
      children: [
        const SizedBox(
          height: 310,
          width: double.infinity,
          child: LoginShowcasePanel(compact: true),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: _buildFormPanel(context),
          ),
        ),
      ],
    );
  }

  Widget _buildFormPanel(BuildContext context, {bool showApk = true}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LnuCard(
          padding: const EdgeInsets.all(24),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _showOtp
                ? _buildOtpForm(context)
                : _selectedRole == null
                ? _buildRoleSelection(context)
                : _buildLoginForm(context),
          ),
        ),
        const SizedBox(height: 20),
        _buildFooterLinks(context, showApk: showApk),
      ],
    );
  }

  Widget _buildRoleSelection(BuildContext context) {
    return Column(
      key: const ValueKey('role-selection'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Welcome to LNUGuide',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          'Choose how you would like to sign in.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: 24),
        LnuButton(
          label: 'Login as Student',
          icon: Symbols.school_rounded,
          expand: true,
          onPressed: () => setState(() => _selectedRole = 'student'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => setState(() => _selectedRole = 'guidance'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Symbols.support_agent_rounded),
          label: const Text('Login as Guidance Personnel'),
        ),
      ],
    );
  }

  Widget _buildLoginForm(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        key: const ValueKey('login-form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IconButton(
            onPressed: _sending
                ? null
                : () => setState(() {
                    _selectedRole = null;
                    _formError = null;
                  }),
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Choose another login',
            icon: const Icon(Symbols.arrow_back_rounded),
          ),
          const SizedBox(height: 14),
          Text(
            _selectedRole == 'student'
                ? 'Student login'
                : 'Guidance Personnel login',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Sign in to access your LNUGuide account.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: context.palette.muted),
          ),
          const SizedBox(height: 24),
          LnuTextField(
            controller: _contactController,
            label: 'Email address',
            hint: 'name@gmail.com',
            prefixIcon: Symbols.person_rounded,
            keyboardType: TextInputType.emailAddress,
            validator: _validateContact,
            onChanged: (_) => setState(() {}),
          ),
          if (_formError != null) ...[
            const SizedBox(height: 12),
            _StatusMessage(message: _formError!, isError: true),
          ],
          const SizedBox(height: 18),
          LnuButton(
            label: 'Continue',
            icon: Symbols.arrow_forward_rounded,
            expand: true,
            isLoading: _sending,
            onPressed: _continueToOtp,
          ),
        ],
      ),
    );
  }

  String? _validateContact(String? value) {
    final contact = value?.trim().toLowerCase() ?? '';
    if (contact.isEmpty) return 'Enter your email address.';
    if (!RegExp(r'^[^@\s]+@gmail\.com$').hasMatch(contact)) {
      return 'Enter a valid @gmail.com address.';
    }
    return null;
  }

  Widget _buildOtpForm(BuildContext context) {
    return Column(
      key: const ValueKey('otp-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IconButton(
          onPressed: _verifying
              ? null
              : () {
                  setState(() {
                    _showOtp = false;
                    _otpMessage = null;
                    _otpController.clear();
                  });
                },
          alignment: Alignment.centerLeft,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          tooltip: 'Back to sign in',
          icon: const Icon(Symbols.arrow_back_rounded),
        ),
        const SizedBox(height: 14),
        Text(
          'Verify your email',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          'We sent a 6-digit code to $_maskedContact. It expires in 10 minutes.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: 22),
        LnuTextField(
          controller: _otpController,
          label: 'One-time code',
          hint: '6-digit code',
          prefixIcon: Symbols.lock_rounded,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _cooldown > 0 || _sending || _verifying
                ? null
                : _resendOtp,
            child: Text(
              _cooldown > 0 ? 'Resend OTP in ${_cooldown}s' : 'Resend OTP',
            ),
          ),
        ),
        if (_otpMessage != null) ...[
          const SizedBox(height: 8),
          _StatusMessage(message: _otpMessage!, isError: _otpHasError),
        ],
        const SizedBox(height: 14),
        LnuButton(
          label: 'Verify',
          icon: Symbols.verified_user_rounded,
          expand: true,
          isLoading: _verifying,
          onPressed: _verifyOtp,
        ),
      ],
    );
  }

  Widget _buildFooterLinks(BuildContext context, {bool showApk = true}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (kIsWeb && showApk) ...[
          OutlinedButton.icon(
            onPressed: () =>
                launchUrl(Uri.base.resolve('downloads/LNUGuide.apk')),
            icon: const Icon(Symbols.android_rounded),
            label: const Text('Download the Android app (APK)'),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Android app for students and guidance personnel. Allow "Install unknown apps" when asked.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.palette.muted),
            ),
          ),
        ],
        _buildInfoLinks(context),
      ],
    );
  }

  Widget _buildInfoLinks(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 4,
      runSpacing: 0,
      children: [
        TextButton(
          onPressed: () => _showInfoDialog(
            'Privacy Notice',
            'LNUGuide sends a one-time code to your Gmail address to verify it. Your student information and Student Load are available to you and Guidance Personnel.',
          ),
          child: Text('Privacy Notice'),
        ),
        TextButton(
          onPressed: () => _showInfoDialog(
            'Need help?',
            'Sign in with your @gmail.com address and enter the 6-digit code we email you. Codes expire in 10 minutes. If nothing arrives, check spam or tap Resend OTP.',
          ),
          child: Text('Help'),
        ),
      ],
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError
        ? Theme.of(context).colorScheme.error
        : context.palette.primary;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Symbols.error_rounded : Symbols.info_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}
