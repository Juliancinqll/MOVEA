import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'data/backend.dart';
import 'data/local_backend.dart';
import 'router.dart';
import 'services/api.dart';
import 'state/auth_controller.dart';
import 'state/cart_controller.dart';
import 'state/library_controller.dart';
import 'state/ui_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Backend activo. Para Firebase: crear FirebaseBackend (implements Backend)
  // y cambiar solo esta línea.
  final Backend backend = LocalBackend();
  await backend.init();
  Api.backend = backend;

  final cart = CartController();
  await cart.load();

  runApp(MultiProvider(providers: appProviders(backend, cart), child: const MoveaApp()));
}

/// Estado global de la app. Se reutiliza en los tests.
List<SingleChildWidget> appProviders(Backend backend, CartController cart) => [
      ChangeNotifierProvider(create: (_) => AuthController(backend)),
      ChangeNotifierProvider(create: (ctx) => LibraryController(ctx.read<AuthController>())),
      ChangeNotifierProvider.value(value: cart),
      ChangeNotifierProvider(create: (_) => UiController()),
    ];

class MoveaApp extends StatefulWidget {
  const MoveaApp({super.key});

  @override
  State<MoveaApp> createState() => _MoveaAppState();
}

class _MoveaAppState extends State<MoveaApp> {
  late final GoRouter _router = buildRouter(context.read<AuthController>());

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Móvea — Escuela online de danza',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: _router,
    );
  }
}
