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
  // Si lo del carrito ya es suyo, no hay nada que pagar: se vacía y se le lleva a sus cursos.
  await library.refresh();
  if (cart.items.isEmpty) {
    ui.showToast('Ya tienes esos cursos. ¡A bailar!');
    onLeave?.call();
    router.go('/my-courses');
    return null;
  }

  // Promoción de primera compra: se calcula antes de pagar, con la misma regla que aplica el backend.
  final pricing = CartPricing.compute(cart.items, firstFreeEligible: library.firstFreeEligible, owns: library.owns);
  final hadProducts = cart.hasProducts;
  final res = await Api.checkoutCart(cart.items, shipping: shipping);
  if (res.hasError) return res.error;

  final message = res.data.message;
  if (message != null && message.isNotEmpty && !Api.backend.instantCheckout) {
    cart.clear();
    ui.showToast(message);
    onLeave?.call();
    router.go('/my-courses');
    return null;
  }
  cart.clear();
  await library.refresh();
  onLeave?.call();
  router.go(
    '/checkout/done',
    extra: CheckoutDone(
      courseIds: res.data.enrolledCourseIds,
      freeDiscount: pricing.hasPromo ? pricing.discountCents : null,
      hadProducts: hadProducts,
    ),
  );
  return null;
}

/// Lo que muestra la pantalla de "compra completada".
class CheckoutDone {
  final List<String> courseIds;

  /// Importe de la clase gratis aplicada, si la hubo.
  final int? freeDiscount;
  final bool hadProducts;

  const CheckoutDone({this.courseIds = const [], this.freeDiscount, this.hadProducts = false});
}
