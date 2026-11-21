import 'dart:async';

import 'package:flutter/foundation.dart';

/// Estado global de UI: toast (`.toast`) y apertura del carrito.
class UiController extends ChangeNotifier {
  String? toast;
  Timer? _timer;

  /// Callback que registra el shell para abrir el drawer del carrito.
  VoidCallback? openCartHandler;

  void showToast(String message, {Duration duration = const Duration(milliseconds: 2800)}) {
    _timer?.cancel();
    toast = message;
    notifyListeners();
    _timer = Timer(duration, () {
      toast = null;
      notifyListeners();
    });
  }

  void openCart() => openCartHandler?.call();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
