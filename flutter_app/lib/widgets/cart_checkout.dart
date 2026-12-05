import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../models/promotions.dart';
import '../services/api.dart';
import '../state/auth_controller.dart';
import '../state/cart_controller.dart';
import '../state/library_controller.dart';
import '../state/ui_controller.dart';
import '../utils/format.dart';

/// Envía el carrito (solicitud de acceso o compra simulada según el backend).
/// Lo comparten el panel lateral y la página /cart.
///
/// [onLeave] se llama justo antes de navegar fuera (p. ej. para cerrar el panel).
/// Devuelve el mensaje de error, o null si todo salió bien o se redirigió al login.
Future<String?> submitCart(BuildContext context, {VoidCallback? onLeave, ShippingInfo? shipping}) async {
  final auth = context.read<AuthController>();
  final cart = context.read<CartController>();
  final library = context.read<LibraryController>();
  final ui = context.read<UiController>();
  final router = GoRouter.of(context);

  if (!auth.isLoggedIn) {
    onLeave?.call();
    router.go('/auth');
    return null;
  }
  // Promoción de primera compra: se calcula antes de pagar, con la misma regla que aplica el backend.
  final pricing = CartPricing.compute(cart.items, firstFreeEligible: library.firstFreeEligible, owns: library.owns);
  final res = await Api.checkoutCart(cart.items, shipping: shipping);
  if (res.hasError) return res.error;

  final message = res.data.message;
  if (message != null && message.isNotEmpty) {
    if (Api.backend.instantCheckout) return message;
    cart.clear();
    ui.showToast(message);
    onLeave?.call();
    router.go('/my-courses');
    return null;
  }
  cart.clear();
  await library.refresh();
  ui.showToast(pricing.hasPromo
      ? '¡Compra completada! Tu primera clase fue gratis (−${formatPrice(pricing.discountCents)}).'
      : '¡Compra completada! Ya puedes ver tus cursos.');
  onLeave?.call();
  router.go('/my-courses');
  return null;
}
