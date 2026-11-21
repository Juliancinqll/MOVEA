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

  Future<String?> signIn(String email, String password) => _backend.signIn(email, password);
  Future<String?> signUp(String email, String password, String displayName) =>
      _backend.signUp(email, password, displayName);
  Future<void> signOut() => _backend.signOut();
  Future<String?> resetPassword(String email) => _backend.resetPassword(email);

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
