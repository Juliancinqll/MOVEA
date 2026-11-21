import { useState } from 'react';
import { Menu, Search, ShoppingBag, User as UserIcon, X, LogOut, BookOpen, Shield, GraduationCap } from 'lucide-react';
import { useRouter } from '@/lib/router';
import { useAuth } from '@/lib/auth';
import { useCart } from '@/lib/cart';

const logo = '/Motiva_Dance_Logo_with_Ballerina_Silhouette.png';

export function Header({ onOpenCart }: { onOpenCart: () => void }) {
  const { navigate, path } = useRouter();
  const { profile, isAdmin, signOut } = useAuth();
  const cart = useCart();
  const [menuOpen, setMenuOpen] = useState(false);
  const [userMenuOpen, setUserMenuOpen] = useState(false);
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchValue, setSearchValue] = useState('');

  const isActive = (name: string) => {
    if (name === 'home') return path === '/' || path === '';
    return path.startsWith(`/${name}`);
  };

  const go = (to: string) => {
    navigate(to);
    setMenuOpen(false);
    setUserMenuOpen(false);
  };

  const submitSearch = () => {
    navigate(`/catalog?q=${encodeURIComponent(searchValue)}`);
    setSearchOpen(false);
    setSearchValue('');
  };

  return (
    <>
      <div className="topline">Baila · conecta · vive <span>Escuela online de danza consciente</span></div>
      <header className="navbar">
        <button className="brand" onClick={() => go('/')} aria-label="Ir al inicio">
          <img className="brand-logo" src={logo} alt="Móvea — baila, conecta, vive" />
        </button>
        <nav className={`nav-links ${menuOpen ? 'is-open' : ''}`}>
          <button className={isActive('home') ? 'is-active-nav' : ''} onClick={() => go('/')}>Inicio</button>
          <button className={isActive('catalog') ? 'is-active-nav' : ''} onClick={() => go('/catalog')}>Catálogo</button>
          {profile && <button className={isActive('my-courses') ? 'is-active-nav' : ''} onClick={() => go('/my-courses')}>Mis cursos</button>}
          {isAdmin && <button className={isActive('admin') ? 'is-active-nav' : ''} onClick={() => go('/admin')}>Administración</button>}
          {!profile ? (
            <button className="nav-cta" onClick={() => go('/auth')}>Ingresar</button>
          ) : (
            <button className="nav-cta" onClick={() => go('/profile')}>Mi perfil</button>
          )}
        </nav>
        <div className="header-tools">
          <button onClick={() => setSearchOpen(!searchOpen)} aria-label="Buscar"><Search size={18} /></button>
          <button onClick={onOpenCart} aria-label="Abrir carrito" className="cart-button">
            <ShoppingBag size={19} />
            {cart.count > 0 && <b>{cart.count}</b>}
          </button>
          {profile ? (
            <div className="user-menu-wrap">
              <button className="user-avatar-btn" onClick={() => setUserMenuOpen(!userMenuOpen)} aria-label="Menú de usuario">
                {profile.avatar_url ? <img src={profile.avatar_url} alt="" /> : <UserIcon size={18} />}
              </button>
              {userMenuOpen && (
                <div className="user-dropdown" onClick={(e) => e.stopPropagation()}>
                  <div className="user-dropdown-header">
                    <strong>{profile.display_name || 'Perfil'}</strong>
                    <span>{profile.email}</span>
                  </div>
                  <button onClick={() => go('/my-courses')}><BookOpen size={15} /> Mis cursos</button>
                  <button onClick={() => go('/profile')}><UserIcon size={15} /> Mi perfil</button>
                  {isAdmin && <button onClick={() => go('/admin')}><Shield size={15} /> Administración</button>}
                  <button onClick={async () => { await signOut(); go('/'); }}><LogOut size={15} /> Cerrar sesión</button>
                </div>
              )}
            </div>
          ) : (
            <button onClick={() => go('/auth')} aria-label="Iniciar sesión"><UserIcon size={18} /></button>
          )}
          <button className="menu-toggle" onClick={() => setMenuOpen(!menuOpen)} aria-label="Abrir menú">
            {menuOpen ? <X size={24} /> : <Menu size={24} />}
          </button>
        </div>
      </header>

      {searchOpen && (
        <div className="search-bar">
          <div>
            <Search size={17} />
            <input
              autoFocus
              placeholder="Busca un curso, estilo o instructor"
              value={searchValue}
              onChange={(e) => setSearchValue(e.target.value)}
              onKeyDown={(e) => { if (e.key === 'Enter') submitSearch(); }}
            />
            <button onClick={() => setSearchOpen(false)}><X size={17} /></button>
          </div>
        </div>
      )}

      {userMenuOpen && <div className="dropdown-overlay" onClick={() => setUserMenuOpen(false)} />}
    </>
  );
}

export function Footer() {
  const { navigate } = useRouter();
  const { profile } = useAuth();
  const [notice, setNotice] = useState('');

  const showNotice = (msg: string) => {
    setNotice(msg);
    window.setTimeout(() => setNotice(''), 2800);
  };

  return (
    <>
      <footer>
        <div className="footer-brand">
          <img className="brand-logo" src={logo} alt="Móvea — baila, conecta, vive" />
          <p>Una comunidad para bailar,<br />conectar y vivir.</p>
        </div>
        <div className="footer-links">
          <div>
            <b>Explora</b>
            <button onClick={() => navigate('/catalog')}>Catálogo</button>
            <button onClick={() => navigate('/')}>Inicio</button>
            {profile && <button onClick={() => navigate('/my-courses')}>Mis cursos</button>}
          </div>
          <div>
            <b>Cuenta</b>
            {!profile ? (
              <button onClick={() => navigate('/auth')}>Iniciar sesión</button>
            ) : (
              <>
                <button onClick={() => navigate('/profile')}>Mi perfil</button>
                <button onClick={() => navigate('/my-courses')}>Mi aprendizaje</button>
              </>
            )}
          </div>
          <div>
            <b>Ayuda</b>
            <button onClick={() => showNotice('Escríbenos a hola@movea.dance')}>Contacto</button>
            <button onClick={() => showNotice('Preguntas frecuentes disponibles muy pronto')}>Preguntas frecuentes</button>
          </div>
        </div>
        <div className="footer-social">
          <span>© 2024 Móvea</span>
          <div className="footer-social-icons">
            <a href="#/" aria-label="Instagram"><GraduationCap size={18} /></a>
          </div>
        </div>
      </footer>
      {notice && <div className="toast"><span>{notice}</span></div>}
    </>
  );
}

export function Toast({ message }: { message: string | null }) {
  if (!message) return null;
  return <div className="toast"><span>{message}</span></div>;
}
