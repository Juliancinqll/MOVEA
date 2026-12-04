import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'local_backend.dart';

/// Firebase owns identities and passwords. Catalog, demo purchases, progress
/// and uploaded avatars remain local until their separate data migration.
/// No local account or email address can grant Firebase administrator access.
class FirebaseAuthBackend extends LocalBackend {
  FirebaseAuthBackend({FirebaseAuth? auth})
      : _auth = auth ?? FirebaseAuth.instance,
        super(enableDemoAuth: false);

  final FirebaseAuth _auth;
  final _changes = StreamController<Profile?>.broadcast();
  StreamSubscription<User?>? _subscription;
  late SharedPreferences _preferences;

  @override
  bool get emailChangeRequiresVerification => true;

  @override
  bool get supportsGoogleSignIn => true;

  @override
  bool get usesPasswordSignIn {
    final user = _auth.currentUser;
    return user == null || user.providerData.any((p) => p.providerId == 'password');
  }

  @override
  Profile? get currentUser {
    final user = _auth.currentUser;
    if (user == null) return null;
    return Profile(
      id: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      avatarUrl: _preferences.getString('movea_firebase_avatar_${user.uid}') ??
          user.photoURL,
      role: 'student',
    );
  }

  @override
  Stream<Profile?> get authChanges => _changes.stream;

  @override
  Future<void> init() async {
    await super.init();
    _preferences = await SharedPreferences.getInstance();
    // Firebase restores its own persisted session before protected routes render.
    await _auth.authStateChanges().first;
    _subscription = _auth.userChanges().listen((_) => _publish());
  }

  void _publish() => _changes.add(currentUser);

  Future<String?> _attempt(Future<void> Function() action) async {
    try {
      await action();
      _publish();
      return null;
    } on FirebaseAuthException catch (error) {
      return authErrorMessage(error.code);
    } catch (_) {
      return 'No se pudo completar la solicitud. Inténtalo de nuevo.';
    }
  }

  @override
  Future<String?> signIn(String email, String password) => _attempt(() async {
        await _auth.signInWithEmailAndPassword(
            email: email.trim(), password: password);
      });

  @override
  Future<String?> signUp(
      String email, String password, String displayName) async {
    var accountCreated = false;
    final error = await _attempt(() async {
      final result = await _auth.createUserWithEmailAndPassword(
          email: email.trim(), password: password);
      accountCreated = true;
      await result.user!.updateDisplayName(displayName.trim());
    });
    // A failed display-name update must not report that account creation failed:
    // the user is already registered and can edit their name from the profile.
    return accountCreated ? null : error;
  }

  /// Registro e inicio de sesión son el mismo paso: si el correo de Google no
  /// tiene cuenta, Firebase la crea. No requiere paquetes adicionales:
  /// web usa ventana emergente y Android/iOS el flujo OAuth de Firebase.
  @override
  Future<String?> signInWithGoogle() async {
    try {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      if (kIsWeb) {
        await _auth.signInWithPopup(provider);
      } else {
        await _auth.signInWithProvider(provider);
      }
      _publish();
      return null;
    } on FirebaseAuthException catch (error) {
      // Cerrar la ventana no es un error: simplemente no se inicia sesión.
      if (googleCancelCodes.contains(error.code)) return null;
      return authErrorMessage(error.code);
    } catch (_) {
      return 'No se pudo completar la solicitud. Inténtalo de nuevo.';
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    _publish();
  }

  @override
  Future<String?> resetPassword(String email) => _attempt(() async {
        try {
          await _auth.sendPasswordResetEmail(email: email.trim());
        } on FirebaseAuthException catch (error) {
          // Do not disclose whether an email has an account.
          if (error.code != 'user-not-found') rethrow;
        }
      });

  @override
  Future<String?> updateProfile(
          {String? displayName,
          Uint8List? avatarBytes,
          bool removeAvatar = false}) =>
      _attempt(() async {
        final user = _requireUser();
        if (displayName != null) {
          await user.updateDisplayName(displayName.trim());
        }
        final key = 'movea_firebase_avatar_${user.uid}';
        if (removeAvatar) {
          await user.updatePhotoURL(null);
          await _preferences.remove(key);
        } else if (avatarBytes != null) {
          await _preferences.setString(
              key, 'data:image/jpeg;base64,${base64Encode(avatarBytes)}');
        }
      });

  User _requireUser() =>
      _auth.currentUser ??
      (throw FirebaseAuthException(code: 'requires-recent-login'));

  Future<User> _reauthenticate(String password) async {
    final user = _requireUser();
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: password),
    );
    return user;
  }

  @override
  Future<String?> changeEmail(String newEmail, String currentPassword) =>
      _attempt(() async {
        final user = await _reauthenticate(currentPassword);
        await user.verifyBeforeUpdateEmail(newEmail.trim());
      });

  @override
  Future<String?> changePassword(String currentPassword, String newPassword) =>
      _attempt(() async {
        final user = await _reauthenticate(currentPassword);
        await user.updatePassword(newPassword);
      });

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    await _changes.close();
    await super.dispose();
  }
}

/// Códigos con los que Firebase avisa de que la persona cerró o canceló Google.
const googleCancelCodes = {
  'popup-closed-by-user',
  'cancelled-popup-request',
  'web-context-canceled',
  'canceled',
};

String authErrorMessage(String code) => switch (code) {
      'invalid-credential' ||
      'invalid-login-credentials' ||
      'wrong-password' ||
      'user-not-found' =>
        'Correo o contraseña incorrectos.',
      'email-already-in-use' => 'Ya existe una cuenta con este correo.',
      'invalid-email' => 'Introduce un correo válido.',
      'weak-password' =>
        'La contraseña no cumple los requisitos de seguridad. Usa al menos 6 caracteres.',
      'user-disabled' => 'Esta cuenta está deshabilitada.',
      'too-many-requests' =>
        'Demasiados intentos. Espera unos minutos y vuelve a intentarlo.',
      'network-request-failed' =>
        'No se pudo conectar. Revisa tu conexión a internet.',
      'operation-not-allowed' ||
      'configuration-not-found' =>
        'Este método de acceso todavía no está habilitado. Contacta con soporte.',
      'popup-blocked' =>
        'El navegador bloqueó la ventana de Google. Permite las ventanas emergentes e inténtalo de nuevo.',
      'account-exists-with-different-credential' =>
        'Ya existe una cuenta con este correo. Inicia sesión con tu contraseña.',
      'requires-recent-login' ||
      'user-token-expired' ||
      'invalid-user-token' =>
        'Inicia sesión de nuevo para realizar este cambio.',
      'unauthorized-domain' =>
        'Este dominio no está autorizado para iniciar sesión.',
      _ => 'No se pudo completar la solicitud. Inténtalo de nuevo.',
    };
