import 'package:flutter/foundation.dart';

import '../models/promotions.dart';
import '../services/api.dart';

/// Configuración de promociones (precios, descuento, tarjetas del inicio), global para toda la app.
/// Mientras carga o si falla la lectura se usan los valores por defecto.
class PromoController extends ChangeNotifier {
  PromoSettings settings = PromoSettings.defaults;
  bool loaded = false;
  bool _disposed = false;

  Future<void> load() async {
    final res = await Api.fetchPromoSettings();
    if (_disposed) return;
    settings = res.data;
    loaded = true;
    notifyListeners();
  }

  /// Guarda y, si salió bien, aplica al instante en toda la app. Devuelve el error o null.
  Future<String?> save(PromoSettings next) async {
    final error = await Api.savePromoSettings(next);
    if (error == null && !_disposed) {
      settings = next;
      notifyListeners();
    }
    return error;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
