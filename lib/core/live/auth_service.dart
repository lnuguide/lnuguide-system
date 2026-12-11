import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'live_backend.dart';

class AuthException implements Exception {
  const AuthException(this.message, {this.retryAfter});

  final String message;
  final int? retryAfter;

  @override
  String toString() => message;
}

class AppUser {
  const AppUser({required this.uid, required this.email, required this.role});

  final String uid;
  final String email;
  final String role;

  bool get isGuidance => role == 'guidance';
}

/// Email OTP sign-in. The code is emailed and checked by the LNUGuide server;
/// a successful check returns a Firebase custom token for a real session.
abstract class AuthService {
  // Replaceable so tests can run without Firebase.
  static AuthService instance = FirebaseAuthService();

  bool get available;
  AppUser? get currentUser;
  Stream<AppUser?> get userChanges;

  Future<void> requestOtp(String email);
  Future<AppUser> verifyOtp(
    String email,
    String code, {
    required String expectedRole,
  });
  Future<void> verifyGuidanceAccess(AppUser user);
  Future<void> signOut();
}

class FirebaseAuthService implements AuthService {
  FirebaseAuthService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;
  AppUser? _current;
  Completer<bool>? _signInDone;
  Completer<void>? _signOutDone;
  int _sessionGeneration = 0;
  String? _blockedUid;

  @override
  bool get available => LiveBackend.ready;

  @override
  AppUser? get currentUser => _current;

  @override
  Stream<AppUser?> get userChanges async* {
    if (!available) {
      yield null;
      return;
    }
    await for (final user in FirebaseAuth.instance.idTokenChanges()) {
      final pending = _signInDone;
      if (pending != null) await pending.future;
      if (FirebaseAuth.instance.currentUser?.uid != user?.uid) continue;
      if (user == null || user.uid == _blockedUid) {
        _current = null;
        yield null;
        continue;
      }
      final result = await user.getIdTokenResult();
      if (FirebaseAuth.instance.currentUser?.uid != user.uid ||
          user.uid == _blockedUid) {
        continue;
      }
      final role = result.claims?['role'];
      if (role != 'student' && role != 'guidance') {
        _current = null;
        yield null;
        continue;
      }
      _current = AppUser(
        uid: user.uid,
        email: user.email ?? result.claims?['email'] as String? ?? '',
        role: role as String,
      );
      yield _current;
    }
  }

  Future<Map<String, dynamic>> _post(
    String name,
    Map<String, String> body,
  ) async {
    if (!available) {
      throw const AuthException(
        'Sign-in is unavailable right now. Please try again later.',
      );
    }
    http.Response response;
    try {
      response = await _client
          .post(
            LiveBackend.endpoint(name),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const AuthException(
        'The request timed out. Check your connection and try again.',
      );
    } catch (_) {
      throw const AuthException(
        'Could not reach LNUGuide. Check your connection and try again.',
      );
    }
    Map<String, dynamic> data;
    try {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw const AuthException('Something went wrong. Please try again.');
    }
    if (response.statusCode >= 400) {
      throw AuthException(
        data['message'] as String? ?? 'Something went wrong. Please try again.',
        retryAfter: (data['retryAfter'] as num?)?.toInt(),
      );
    }
    return data;
  }

  @override
  Future<void> requestOtp(String email) async {
    await _post('otp-request', {'email': email});
  }

  @override
  Future<AppUser> verifyOtp(
    String email,
    String code, {
    required String expectedRole,
  }) async {
    if (expectedRole != 'student' && expectedRole != 'guidance') {
      throw const AuthException('Choose a valid login option.');
    }
    if (_signInDone != null || _signOutDone != null) {
      throw const AuthException('An account change is already in progress.');
    }
    final pending = Completer<bool>();
    _signInDone = pending;
    final generation = _sessionGeneration;
    var succeeded = false;
    var startedSession = false;
    try {
      if (FirebaseAuth.instance.currentUser != null) {
        await FirebaseAuth.instance.signOut();
        _current = null;
      }
      if (generation != _sessionGeneration) {
        throw const AuthException('Sign-in was cancelled. Please try again.');
      }
      final data = await _post('otp-verify', {
        'email': email,
        'code': code,
        'expectedRole': expectedRole,
      });
      final token = data['token'];
      if (data['role'] != expectedRole || token is! String || token.isEmpty) {
        throw const AuthException(
          'This account cannot use the selected login option.',
        );
      }
      if (generation != _sessionGeneration) {
        throw const AuthException('Sign-in was cancelled. Please try again.');
      }
      final credential = await FirebaseAuth.instance.signInWithCustomToken(
        token,
      );
      startedSession = true;
      final user = credential.user;
      _blockedUid = user?.uid;
      final claims = await user?.getIdTokenResult();
      final authenticatedEmail = user?.email ?? claims?.claims?['email'];
      if (user == null ||
          claims?.claims?['role'] != expectedRole ||
          authenticatedEmail is! String ||
          authenticatedEmail.trim().toLowerCase() !=
              email.trim().toLowerCase() ||
          generation != _sessionGeneration) {
        throw const AuthException(
          'Could not verify the selected account. Please sign in again.',
        );
      }
      final appUser = AppUser(
        uid: user.uid,
        email: email.trim().toLowerCase(),
        role: expectedRole,
      );
      _blockedUid = null;
      _current = appUser;
      succeeded = true;
      return appUser;
    } catch (error, stack) {
      if (startedSession) {
        try {
          await FirebaseAuth.instance.signOut();
        } on FirebaseAuthException {
          throw const AuthException(
            'Could not end the unverified session. Please restart the app.',
          );
        }
      }
      if (error is FirebaseAuthException) {
        throw const AuthException(
          'Could not start your session. Please try again.',
        );
      }
      Error.throwWithStackTrace(error, stack);
    } finally {
      pending.complete(succeeded);
      _signInDone = null;
    }
  }

  @override
  Future<void> verifyGuidanceAccess(AppUser user) async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (!available ||
        _signOutDone != null ||
        firebaseUser == null ||
        firebaseUser.uid != user.uid) {
      throw const AuthException('Your session could not be verified.');
    }
    final idToken = await firebaseUser.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw const AuthException('Your session could not be verified.');
    }
    http.Response response;
    try {
      response = await _client
          .post(
            LiveBackend.endpoint('guidance-access'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: '{}',
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const AuthException('Account verification timed out. Try again.');
    } on http.ClientException {
      throw const AuthException('Could not verify your account. Try again.');
    }
    if (response.statusCode != 200) {
      throw const AuthException(
        'Could not verify active Guidance access. Please try again or contact the Guidance Office.',
      );
    }
    final Object? data;
    try {
      data = jsonDecode(response.body);
    } on FormatException {
      throw const AuthException(
        'Account verification returned an invalid response.',
      );
    }
    if (data is! Map ||
        data['canManageStudentStatus'] != true ||
        FirebaseAuth.instance.currentUser?.uid != user.uid ||
        _signOutDone != null) {
      throw const AuthException('Your Guidance access could not be verified.');
    }
  }

  @override
  Future<void> signOut() async {
    final existing = _signOutDone;
    if (existing != null) return existing.future;
    final signingOut = Completer<void>();
    _signOutDone = signingOut;
    _sessionGeneration++;
    _current = null;
    try {
      final pending = _signInDone;
      if (pending != null) await pending.future;
      if (available) {
        await FirebaseAuth.instance.signOut();
        _blockedUid = null;
      }
      signingOut.complete();
    } catch (error, stack) {
      signingOut.completeError(error, stack);
      return signingOut.future;
    } finally {
      _signOutDone = null;
    }
  }
}
