import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/backend.dart';
import '../models/models.dart';

/// Estado de sesión para la UI (equivalente a src/lib/auth.tsx).
/// No sabe qué backend hay detrás: solo usa la interfaz [Backend].
class AuthController extends ChangeNotifier {
  AuthController(this._backend) {
    profile = _backend.currentUser;
    _sub = _backend.authChanges.listen((p) {
      profile = p;
      notifyListeners();
    });
  }

  final Backend _backend;
  StreamSubscription<Profile?>? _sub;

  Profile? profile;

  /// Se mantiene por compatibilidad con el router; la sesión se restaura
  /// antes de arrancar la app, así que nunca queda "cargando".
  final bool loading = false;

  bool get isLoggedIn => profile != null;
  bool get isAdmin => profile?.isAdmin ?? false;
  bool get supportsDemoAccounts => _backend.supportsDemoAccounts;
  bool get supportsGoogleSignIn => _backend.supportsGoogleSignIn;
  bool get usesPasswordSignIn => _backend.usesPasswordSignIn;
  bool get emailChangeRequiresVerification => _backend.emailChangeRequiresVerification;

  // Update before the caller navigates; Firebase stream delivery may lag behind
  // the completed request, otherwise the router can still see a signed-out user.
  Future<String?> signIn(String email, String password) async {
    final error = await _backend.signIn(email, password);
    _syncProfile();
    return error;
  }

  Future<String?> signUp(String email, String password, String displayName) async {
    final error = await _backend.signUp(email, password, displayName);
    _syncProfile();
    return error;
  }

  Future<String?> signInWithGoogle() async {
    final error = await _backend.signInWithGoogle();
    _syncProfile();
    return error;
  }

  Future<void> signOut() async {
    await _backend.signOut();
    _syncProfile();
  }

  void _syncProfile() {
    profile = _backend.currentUser;
    notifyListeners();
  }
  Future<String?> resetPassword(String email) => _backend.resetPassword(email);

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
