import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import type { CartItem } from './types';

const STORAGE_KEY = 'movea_cart';

interface CartContextValue {
  items: CartItem[];
  addItem: (item: CartItem) => void;
  removeItem: (item_type: string, item_id: string) => void;
  clear: () => void;
  hasItem: (item_type: string, item_id: string) => boolean;
  totalCents: number;
  count: number;
}

const CartContext = createContext<CartContextValue | undefined>(undefined);

export function CartProvider({ children }: { children: ReactNode }) {
  const [items, setItems] = useState<CartItem[]>(() => {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      return raw ? (JSON.parse(raw) as CartItem[]) : [];
    } catch {
      return [];
    }
  });

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(items));
    } catch {
      // ignore
    }
  }, [items]);

  const value: CartContextValue = {
    items,
    addItem(item) {
      setItems((prev) => {
        if (prev.some((p) => p.item_type === item.item_type && p.item_id === item.item_id)) return prev;
        return [...prev, item];
      });
    },
    removeItem(item_type, item_id) {
      setItems((prev) => prev.filter((p) => !(p.item_type === item_type && p.item_id === item_id)));
    },
    clear() {
      setItems([]);
    },
    hasItem(item_type, item_id) {
      return items.some((p) => p.item_type === item_type && p.item_id === item_id);
    },
    get totalCents() {
      return items.reduce((sum, i) => sum + i.price_cents, 0);
    },
    get count() {
      return items.length;
    },
  };

  return <CartContext.Provider value={value}>{children}</CartContext.Provider>;
}

export function useCart() {
  const ctx = useContext(CartContext);
  if (!ctx) throw new Error('useCart must be used within CartProvider');
  return ctx;
}
