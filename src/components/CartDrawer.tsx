import { X, ShoppingBag, ArrowRight, Lock, CheckCircle2 } from 'lucide-react';
import { useCart } from '@/lib/cart';
import { useAuth } from '@/lib/auth';
import { useRouter } from '@/lib/router';
import { formatPrice } from '@/lib/format';
import { checkoutCart } from '@/lib/api';
import { useState } from 'react';

export function CartDrawer({ open, onClose }: { open: boolean; onClose: () => void }) {
  const cart = useCart();
  const { session, profile } = useAuth();
  const { navigate } = useRouter();
  const [checkingOut, setCheckingOut] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (!open) return null;

  const handleCheckout = async () => {
    if (!session) {
      onClose();
      navigate('/auth');
      return;
    }
    setCheckingOut(true);
    setError(null);
    const items = cart.items.map((i) => ({ item_type: i.item_type, item_id: i.item_id }));
    const { data, error: err } = await checkoutCart(items);
    setCheckingOut(false);
    if (err) {
      setError(err);
      return;
    }
    if (data?.message) {
      setError(data.message);
      return;
    }
    cart.clear();
    onClose();
    navigate('/my-courses');
  };

  return (
    <>
      <div className="drawer-backdrop" onClick={onClose}>
        <aside className="cart-drawer" onClick={(e) => e.stopPropagation()}>
          <div className="drawer-heading">
            <div>
              <span className="section-kicker">Tu selección</span>
              <h2>Carrito <small>{cart.count} {cart.count === 1 ? 'artículo' : 'artículos'}</small></h2>
            </div>
            <button onClick={onClose} aria-label="Cerrar carrito"><X size={20} /></button>
          </div>

          {cart.count === 0 ? (
            <div className="empty-cart">
              <ShoppingBag size={30} />
              <p>Tu carrito está esperando<br />algo que te mueva.</p>
              <button className="text-link" onClick={() => { onClose(); navigate('/catalog'); }}>
                Explorar clases <ArrowRight size={15} />
              </button>
            </div>
          ) : (
            <>
              <div className="cart-items">
                {cart.items.map((item) => (
                  <div className="cart-item" key={`${item.item_type}-${item.item_id}`}>
                    <div className="cart-item-left">
                      {item.image_url ? (
                        <img src={item.image_url} alt="" className="cart-item-img" />
                      ) : (
                        <div className="cart-item-img-placeholder"><ShoppingBag size={16} /></div>
                      )}
                      <div>
                        <b>{item.title}</b>
                        <span>{item.item_type === 'package' ? 'Paquete' : 'Curso'}</span>
                      </div>
                    </div>
                    <div className="cart-item-right">
                      <strong>{formatPrice(item.price_cents)}</strong>
                      <button className="remove-item-btn" onClick={() => cart.removeItem(item.item_type, item.item_id)}>
                        <X size={14} />
                      </button>
                    </div>
                  </div>
                ))}
              </div>

              <div className="cart-total-row">
                <span>Total</span>
                <strong>{formatPrice(cart.totalCents)}</strong>
              </div>

              {error && <div className="cart-error">{error}</div>}

              {session ? (
                <button className="checkout-button" onClick={handleCheckout} disabled={checkingOut}>
                  {checkingOut ? 'Procesando...' : <>Pagar <ArrowRight size={17} /></>}
                </button>
              ) : (
                <button className="checkout-button" onClick={handleCheckout}>
                  Inicia sesión para pagar <ArrowRight size={17} />
                </button>
              )}

              <p className="cart-note">
                {session && profile ? (
                  <><CheckCircle2 size={13} /> Pago simulado · no se cobra nada</>
                ) : (
                  <><Lock size={13} /> Necesitas una cuenta para completar la compra</>
                )}
              </p>
            </>
          )}
        </aside>
      </div>
    </>
  );
}
