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
  int get count => _items.length;
  int get totalCents => _items.fold(0, (s, i) => s + i.priceCents);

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

  bool hasItem(String itemType, String itemId) =>
      _items.any((p) => p.itemType == itemType && p.itemId == itemId);

  void addItem(CartItem item) {
    if (hasItem(item.itemType, item.itemId)) return;
    _items.add(item);
    notifyListeners();
    _save();
  }

  void removeItem(String itemType, String itemId) {
    _items.removeWhere((p) => p.itemType == itemType && p.itemId == itemId);
    notifyListeners();
    _save();
  }

  void clear() {
    _items.clear();
    notifyListeners();
    _save();
  }
}
