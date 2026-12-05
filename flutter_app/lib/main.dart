import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'data/backend.dart';
import 'data/firebase_backend.dart';
import 'router.dart';
import 'services/api.dart';
import 'services/firebase_runtime.dart';
import 'state/auth_controller.dart';
import 'state/cart_controller.dart';
import 'state/library_controller.dart';
import 'state/promo_controller.dart';
import 'state/ui_controller.dart';
import 'theme/app_theme.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final Backend backend;
  try {
    await FirebaseRuntime.initialize();
    backend = FirebaseBackend();
    await backend.init();
  } catch (_) {
    runApp(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No pudimos iniciar Movea. Revisa tu conexión e inténtalo de nuevo.',
                  textAlign: TextAlign.center,
                  style: AppText.serif(size: 18, color: AppColors.wine, height: 1.5),
                ),
                const SizedBox(height: 20),
                MoveaButton(label: 'Reintentar', onPressed: main),
              ],
            ),
          ),
        ),
      ),
    ));
    return;
  }
  Api.backend = backend;

  final cart = CartController();
  await cart.load();

  runApp(MultiProvider(providers: appProviders(backend, cart), child: const MoveaApp()));
}

/// Estado global de la app. Se reutiliza en los tests.
List<SingleChildWidget> appProviders(Backend backend, CartController cart) => [
      ChangeNotifierProvider(create: (_) => AuthController(backend)),
      ChangeNotifierProvider.value(value: cart),
      ChangeNotifierProvider(
        create: (ctx) => LibraryController(ctx.read<AuthController>(), onRefreshed: (lib) => cart.pruneOwned(lib.owns)),
      ),
      ChangeNotifierProvider(create: (_) => UiController()),
      ChangeNotifierProvider(create: (_) => PromoController()..load()),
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
      title: 'Movea — Escuela online de danza',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: _router,
    );
  }
}
