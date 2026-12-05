import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:movea/data/firebase_auth_backend.dart';
import 'package:movea/pages/auth_page.dart';
import 'package:movea/state/auth_controller.dart';
import 'package:movea/state/cart_controller.dart';
import 'package:movea/state/promo_controller.dart';
import 'package:movea/state/ui_controller.dart';
import 'package:movea/theme/app_theme.dart';
import 'package:movea/widgets/common.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AppText.useGoogleFonts = false;
  late FakeAuth auth;
  late FirebaseAuthBackend backend;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    auth = FakeAuth();
    backend = FirebaseAuthBackend(auth: auth);
    await backend.init();
  });

  tearDown(() async {
    await backend.dispose();
    await auth.events.close();
  });

  testWidgets('Firebase login hides demo accounts and navigates after success', (tester) async {
    final controller = AuthController(backend);
    final router = GoRouter(initialLocation: '/auth', routes: [
      GoRoute(path: '/auth', builder: (_, __) => const Scaffold(body: SingleChildScrollView(child: AuthPage()))),
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('Signed in'))),
    ]);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: controller),
        ChangeNotifierProvider(create: (_) => CartController()),
        ChangeNotifierProvider(create: (_) => PromoController()),
        ChangeNotifierProvider(create: (_) => UiController()),
      ],
      child: MaterialApp.router(routerConfig: router, theme: AppTheme.light()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('CUENTAS DE PRUEBA'), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, 'student@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'password123');
    final submit = find.widgetWithText(MoveaButton, 'Iniciar sesión');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Signed in'), findsOneWidget);
    expect(controller.isLoggedIn, isTrue);
    await tester.pumpWidget(const SizedBox());
    router.dispose();
    controller.dispose();
  });

  test('registration uses Firebase and never saves passwords locally',
      () async {
    expect(
        await backend.signUp('  student@example.com  ', 'password123', ' Ana '),
        isNull);
    expect(auth.lastEmail, 'student@example.com');
    expect(auth.lastPassword, 'password123');
    expect(backend.currentUser?.id, 'firebase-student@example.com');
    expect(backend.currentUser?.displayName, 'Ana');
    expect(backend.currentUser?.isAdmin, isFalse);
    expect(backend.supportsDemoAccounts, isFalse);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.containsKey('movea_users'), isFalse);
    expect(preferences.containsKey('movea_session'), isFalse);
  });

  test('restores Firebase identity, ignoring a stored local administrator',
      () async {
    await backend.dispose();
    SharedPreferences.setMockInitialValues({
      'movea_session': 'demo-admin',
      'movea_users': jsonEncode({
        'admin@movea.dance': {
          'id': 'demo-admin',
          'email': 'admin@movea.dance',
          'role': 'admin'
        },
      }),
    });
    auth.currentUser = FakeUser('real-uid', 'admin@movea.dance');
    backend = FirebaseAuthBackend(auth: auth);
    await backend.init();
    expect(backend.currentUser?.id, 'real-uid');
    expect(backend.currentUser?.isAdmin, isFalse);
    await auth.signOut();
    expect(backend.currentUser, isNull);
  });

  test('auth controller follows login, profile changes, and logout', () async {
    final controller = AuthController(backend);
    addTearDown(controller.dispose);
    expect(
        await controller.signIn('student@example.com', 'password123'), isNull);
    await Future<void>.delayed(Duration.zero);
    expect(controller.isLoggedIn, isTrue);
    expect(await backend.updateProfile(displayName: 'Updated'), isNull);
    await Future<void>.delayed(Duration.zero);
    expect(controller.profile?.displayName, 'Updated');
    await controller.signOut();
    await Future<void>.delayed(Duration.zero);
    expect(controller.isLoggedIn, isFalse);
  });

  test('failed login returns a readable error and no local fallback', () async {
    auth.failure = 'invalid-credential';
    expect(await backend.signIn('admin@movea.dance', 'admin123'),
        'Correo o contraseña incorrectos.');
    expect(backend.currentUser, isNull);
    auth.failure = 'network-request-failed';
    expect(await backend.signIn('student@example.com', 'password123'),
        contains('conexión'));
    auth.failure = 'operation-not-allowed';
    expect(await backend.signUp('student@example.com', 'password123', 'Name'),
        contains('habilitado'));
  });

  test('Google sign-in creates the session and marks the account as Google-only', () async {
    expect(backend.supportsGoogleSignIn, isTrue);
    expect(await backend.signInWithGoogle(), isNull);
    expect(backend.currentUser?.email, 'maria@gmail.com');
    expect(backend.currentUser?.displayName, 'Maria Google');
    expect(backend.usesPasswordSignIn, isFalse);
  });

  test('email and password accounts keep password management', () async {
    expect(await backend.signIn('student@example.com', 'password123'), isNull);
    expect(backend.usesPasswordSignIn, isTrue);
  });

  test('closing the Google window is not an error and does not sign in', () async {
    for (final code in googleCancelCodes) {
      auth.failure = code;
      expect(await backend.signInWithGoogle(), isNull, reason: code);
      expect(backend.currentUser, isNull, reason: code);
    }
  });

  test('Google sign-in failures return readable messages', () async {
    auth.failure = 'popup-blocked';
    expect(await backend.signInWithGoogle(), contains('ventanas emergentes'));
    auth.failure = 'operation-not-allowed';
    expect(await backend.signInWithGoogle(), contains('habilitado'));
    auth.failure = 'account-exists-with-different-credential';
    expect(await backend.signInWithGoogle(), contains('contraseña'));
    auth.failure = 'unauthorized-domain';
    expect(await backend.signInWithGoogle(), contains('dominio'));
    expect(backend.currentUser, isNull);
  });

  test('password reset calls Firebase and does not reveal missing accounts',
      () async {
    expect(await backend.resetPassword(' student@example.com '), isNull);
    expect(auth.resetEmail, 'student@example.com');
    auth.failure = 'user-not-found';
    expect(await backend.resetPassword('missing@example.com'), isNull);
    auth.failure = 'network-request-failed';
    expect(await backend.resetPassword('student@example.com'),
        contains('conexión'));
  });

  test(
      'password and email updates reauthenticate and email awaits verification',
      () async {
    await backend.signIn('student@example.com', 'password123');
    final user = auth.currentUser!;
    expect(
        await backend.changePassword('old-password', 'new-password'), isNull);
    expect(user.actions, ['reauthenticate', 'password']);
    expect(user.newPassword, 'new-password');
    user.actions.clear();
    expect(
        await backend.changeEmail('new@example.com', 'new-password'), isNull);
    expect(user.actions, ['reauthenticate', 'verify-email']);
    expect(user.pendingEmail, 'new@example.com');
    expect(backend.currentUser?.email, 'student@example.com');
    expect(backend.emailChangeRequiresVerification, isTrue);
  });

  test('a rejected reauthentication prevents password changes', () async {
    await backend.signIn('student@example.com', 'password123');
    auth.currentUser!.rejectReauthentication = true;
    expect(await backend.changePassword('wrong-password', 'new-password'),
        isNotNull);
    expect(auth.currentUser!.newPassword, isNull);
  });

  test('local progress stays isolated by Firebase UID across sessions',
      () async {
    await backend.signIn('first@example.com', 'password123');
    expect(await backend.upsertProgress('lesson-1', true, 50), isNull);
    await backend.signOut();
    expect((await backend.fetchLessonProgress()).data, isEmpty);
    await backend.signIn('second@example.com', 'password123');
    expect((await backend.fetchLessonProgress()).data, isEmpty);
    await backend.signIn('first@example.com', 'password123');
    expect((await backend.fetchLessonProgress()).data['lesson-1']?.completed,
        isTrue);
  });

  test(
      'a display-name failure does not report an already-created account as failed',
      () async {
    auth.rejectDisplayName = true;
    expect(await backend.signUp('student@example.com', 'password123', 'Name'),
        isNull);
    expect(backend.currentUser?.email, 'student@example.com');
  });
}

class FakeAuth implements FirebaseAuth {
  @override
  FakeUser? currentUser;
  final events = StreamController<User?>.broadcast();
  String? failure;
  String? lastEmail;
  String? lastPassword;
  String? resetEmail;
  bool rejectDisplayName = false;

  void checkFailure() {
    if (failure != null) throw FirebaseAuthException(code: failure!);
  }

  @override
  Stream<User?> authStateChanges() => Stream.value(currentUser);

  @override
  Stream<User?> userChanges() => events.stream;

  @override
  Future<UserCredential> signInWithEmailAndPassword(
      {required String email, required String password}) async {
    checkFailure();
    lastEmail = email;
    lastPassword = password;
    currentUser = FakeUser('firebase-$email', email)
      ..rejectDisplayName = rejectDisplayName;
    events.add(currentUser);
    return FakeCredential(currentUser!);
  }

  @override
  Future<UserCredential> signInWithProvider(AuthProvider provider) async {
    checkFailure();
    currentUser = FakeUser('google-uid', 'maria@gmail.com')
      ..displayName = 'Maria Google'
      ..providerIds = ['google.com'];
    events.add(currentUser);
    return FakeCredential(currentUser!);
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword(
          {required String email, required String password}) =>
      signInWithEmailAndPassword(email: email, password: password);

  @override
  Future<void> signOut() async {
    currentUser = null;
    events.add(null);
  }

  @override
  Future<void> sendPasswordResetEmail(
      {required String email, ActionCodeSettings? actionCodeSettings}) async {
    checkFailure();
    resetEmail = email;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeCredential implements UserCredential {
  FakeCredential(this.user);
  @override
  final User user;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeUser implements User {
  FakeUser(this.uid, this.email);
  @override
  final String uid;
  @override
  final String email;
  @override
  String? displayName;
  @override
  String? photoURL;
  final actions = <String>[];
  List<String> providerIds = ['password'];
  @override
  List<UserInfo> get providerData => [for (final id in providerIds) FakeInfo(id)];
  String? pendingEmail;
  String? newPassword;
  bool rejectReauthentication = false;
  bool rejectDisplayName = false;

  @override
  Future<void> updateDisplayName(String? name) async {
    if (rejectDisplayName) {
      throw FirebaseAuthException(code: 'network-request-failed');
    }
    displayName = name;
  }

  @override
  Future<void> updatePhotoURL(String? url) async => photoURL = url;

  @override
  Future<UserCredential> reauthenticateWithCredential(
      AuthCredential credential) async {
    if (rejectReauthentication) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    actions.add('reauthenticate');
    return FakeCredential(this);
  }

  @override
  Future<void> updatePassword(String password) async {
    actions.add('password');
    newPassword = password;
  }

  @override
  Future<void> verifyBeforeUpdateEmail(String email,
      [ActionCodeSettings? actionCodeSettings]) async {
    actions.add('verify-email');
    pendingEmail = email;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeInfo implements UserInfo {
  FakeInfo(this.providerId);
  @override
  final String providerId;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
