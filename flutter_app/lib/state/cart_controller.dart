import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

/// Equivalente a src/lib/cart.tsx. Persiste en SharedPreferences
/// (en web equivale a localStorage, misma clave `movea_cart`).
class CartController extends ChangeNotifier {
  static const _storageKey = 'movea_cart';

  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);
  /// Artículos en el carrito (los productos cuentan por unidad).
  int get count => _items.fold(0, (s, i) => s + i.quantity);
  int get totalCents => _items.fold(0, (s, i) => s + i.lineCents);
  bool get hasProducts => _items.any((i) => i.isProduct);

  /// Quita los cursos que la alumna ya tiene (comprados, regalados o por suscripción).
  /// Devuelve los títulos quitados.
  List<String> pruneOwned(bool Function(String courseId) owns) {
    final removed = _items.where((i) => i.itemType == 'course' && owns(i.itemId)).toList();
    if (removed.isEmpty) return const [];
    _items.removeWhere(removed.contains);
    notifyListeners();
    _save();
    return [for (final i in removed) i.title];
  }

  /// Máximo de unidades de un mismo producto y talla por compra.
  static const maxQuantity = 10;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null) {
        final list = jsonDecode(raw) as List<dynamic>;
        _items
          ..clear()
          ..addAll(list.map((e) => CartItem.fromJson(e as Map<String, dynamic>)));
        notifyListeners();
      }
    } catch (_) {
      // ignorar datos corruptos
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(_items.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  bool hasItem(String itemType, String itemId, [String? variant]) =>
      _items.any((p) => p.isLine(itemType, itemId, variant));

  /// Cursos y paquetes no se repiten. Un producto con la misma talla suma una unidad.
  void addItem(CartItem item) {
    final i = _items.indexWhere((p) => p.isLine(item.itemType, item.itemId, item.variant));
    if (i >= 0) {
      if (!item.isProduct) return;
      _items[i] = _items[i].withQuantity((_items[i].quantity + item.quantity).clamp(1, maxQuantity));
    } else {
      _items.add(item);
    }
    notifyListeners();
    _save();
  }

  void setQuantity(String itemType, String itemId, String? variant, int quantity) {
    final i = _items.indexWhere((p) => p.isLine(itemType, itemId, variant));
    if (i < 0) return;
    if (quantity < 1) return removeItem(itemType, itemId, variant);
    _items[i] = _items[i].withQuantity(quantity.clamp(1, maxQuantity));
    notifyListeners();
    _save();
  }

  void removeItem(String itemType, String itemId, [String? variant]) {
    _items.removeWhere((p) => p.isLine(itemType, itemId, variant));
    notifyListeners();
    _save();
  }

  void clear() {
    _items.clear();
    notifyListeners();
    _save();
  }
}
