import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/live/auth_service.dart';
import '../../../core/live/live_session.dart';
import '../../../core/live/student_repository.dart';
import '../../../demo/enrollment_verification_data.dart';
import '../../guidance/presentation/guidance_dashboard_page.dart';
import '../../student/presentation/enrollment_verification_page.dart';
import '../../student/presentation/student_dashboard_page.dart';
import '../../student/presentation/student_onboarding_page.dart';
import 'login_page.dart';

/// Chooses the screen from the real sign-in state:
/// signed out -> login, guidance -> dashboard, student -> onboarding,
/// verification or dashboard depending on their approval status.
class SessionGate extends StatelessWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: AuthService.instance.userChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _Loading();
        }
        final user = snapshot.data;
        if (user == null) {
          Future.microtask(() {
            if (AuthService.instance.currentUser == null) LiveSession.clear();
          });
          return const LoginPage();
        }
        if (user.isGuidance) {
          return _GuidanceSession(key: ValueKey(user.uid), user: user);
        }
        if (user.role == 'student') {
          return _StudentSession(key: ValueKey(user.uid), user: user);
        }
        return _Problem(
          message: 'Your account role could not be verified.',
          onRetry: () => AuthService.instance.signOut(),
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _Problem extends StatelessWidget {
  const _Problem({
    required this.message,
    required this.onRetry,
    this.showSignOut = true,
  });

  final String message;
  final VoidCallback onRetry;
  final bool showSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Symbols.cloud_off_rounded, size: 40),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
              if (showSignOut)
                TextButton(
                  onPressed: () => AuthService.instance.signOut(),
                  child: const Text('Sign out'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuidanceSession extends StatefulWidget {
  const _GuidanceSession({super.key, required this.user});

  final AppUser user;

  @override
  State<_GuidanceSession> createState() => _GuidanceSessionState();
}

class _GuidanceSessionState extends State<_GuidanceSession> {
  StreamSubscription<List<StudentRecord>>? _sub;
  bool _loaded = false;
  bool _endingSession = false;
  bool _accessDenied = false;
  Object? _error;
  int _listenGeneration = 0;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  Future<void> _listen() async {
    final generation = ++_listenGeneration;
    _sub?.cancel();
    setState(() {
      _error = null;
      _loaded = false;
    });
    try {
      await AuthService.instance.verifyGuidanceAccess(widget.user);
    } catch (error) {
      if (mounted && generation == _listenGeneration) {
        setState(() => _error = error);
      }
      return;
    }
    if (!mounted ||
        generation != _listenGeneration ||
        AuthService.instance.currentUser?.uid != widget.user.uid) {
      return;
    }
    _sub = StudentRepository.instance.watchAll().listen(
      (records) {
        if (!mounted ||
            _accessDenied ||
            AuthService.instance.currentUser?.uid != widget.user.uid) {
          return;
        }
        LiveSession.applyRoster(widget.user, records);
        if (mounted) setState(() => _loaded = true);
      },
      onError: (Object e) {
        if (e is FirebaseException && e.code == 'permission-denied') {
          _accessDenied = true;
          if (mounted) unawaited(_endDeniedSession());
        } else if (mounted) {
          setState(() => _error = e);
        }
      },
    );
  }

  Future<void> _endDeniedSession() async {
    if (_endingSession) return;
    setState(() {
      _endingSession = true;
      _error = null;
    });
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.isFirst);
    LiveSession.clear();
    try {
      await AuthService.instance.signOut();
    } catch (error) {
      debugPrint('Could not sign out a Guidance session: $error');
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _endingSession = false);
    }
  }

  @override
  void dispose() {
    _listenGeneration++;
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return _Problem(
        message: _accessDenied
            ? 'Your account access could not be verified and your session could not be ended. Try again.'
            : 'Could not verify Guidance access or load student records. Check your connection and try again.',
        onRetry: _accessDenied ? _endDeniedSession : _listen,
        showSignOut: !_accessDenied,
      );
    }
    if (_endingSession || _accessDenied) return const _Loading();
    return _loaded ? const GuidanceDashboardPage() : const _Loading();
  }
}

class _StudentSession extends StatefulWidget {
  const _StudentSession({super.key, required this.user});

  final AppUser user;

  @override
  State<_StudentSession> createState() => _StudentSessionState();
}

class _StudentSessionState extends State<_StudentSession> {
  StreamSubscription<StudentRecord?>? _sub;
  StudentRecord? _record;
  bool _loaded = false;
  bool _editing = false;
  bool _restricting = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    _sub?.cancel();
    setState(() {
      _error = null;
      _loaded = false;
    });
    _sub = StudentRepository.instance
        .watchOwn(widget.user.uid)
        .listen(
          (record) {
            if (!mounted ||
                AuthService.instance.currentUser?.uid != widget.user.uid) {
              return;
            }
            if (_record?.accountStatus.isRestricted == true) return;
            if (record != null && record.accountStatus.isRestricted) {
              _record = record;
              if (!_restricting) unawaited(_endRestrictedSession());
              return;
            }
            if (record != null) LiveSession.applyStudent(widget.user, record);
            if (mounted) {
              setState(() {
                _record = record;
                _loaded = true;
              });
            }
          },
          onError: (Object e) {
            if (mounted) setState(() => _error = e);
          },
        );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _signOut() => AuthService.instance.signOut();

  Future<void> _endRestrictedSession() async {
    if (_restricting) return;
    setState(() {
      _restricting = true;
      _error = null;
    });
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route.isFirst);
    LiveSession.clear();
    try {
      await AuthService.instance.signOut();
    } catch (error) {
      debugPrint('Could not sign out a restricted student: $error');
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _restricting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return _Problem(
        message: _record?.accountStatus.isRestricted == true
            ? 'Could not end your session. Check your connection and try again.'
            : 'Could not load your record. Check your connection.',
        onRetry: _record?.accountStatus.isRestricted == true
            ? _endRestrictedSession
            : _listen,
        showSignOut: _record?.accountStatus.isRestricted != true,
      );
    }
    if (_restricting || _record?.accountStatus.isRestricted == true) {
      return const _Loading();
    }
    if (!_loaded) return const _Loading();
    final record = _record;
    if (record == null) {
      return StudentOnboardingPage(user: widget.user, onSignOut: _signOut);
    }
    if (record.status == EnrollmentStatus.verified) {
      return const StudentDashboardPage();
    }
    final editable = record.status != EnrollmentStatus.pending;
    if (_editing && editable) {
      return StudentOnboardingPage(
        user: widget.user,
        existing: record,
        onCancel: () => setState(() => _editing = false),
        onSaved: () => setState(() => _editing = false),
      );
    }
    return EnrollmentVerificationPage(
      onSignOut: _signOut,
      onEditProfile: editable ? () => setState(() => _editing = true) : null,
    );
  }
}
