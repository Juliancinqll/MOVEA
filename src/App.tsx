import { useState } from 'react';
import {
  ArrowDownRight,
  ArrowRight,
  Check,
  Clock3,
  Instagram,
  Menu,
  Play,
  Search,
  ShoppingBag,
  Sparkles,
  Star,
  Users,
  X,
  Youtube,
} from 'lucide-react';

const logo = '/Motiva_Dance_Logo_with_Ballerina_Silhouette.png';

const danceImages = {
  hero: 'https://images.pexels.com/photos/5680215/pexels-photo-5680215.jpeg?auto=compress&cs=tinysrgb&h=650&w=940',
  feet: 'https://images.pexels.com/photos/5254988/pexels-photo-5254988.jpeg?auto=compress&cs=tinysrgb&h=650&w=940',
  class: 'https://images.pexels.com/photos/3873023/pexels-photo-3873023.jpeg?auto=compress&cs=tinysrgb&h=650&w=940',
};

type Course = { title: string; level: string; details: string; image: string; accent: string; duration: string; lessons: number; price: string };
type Product = { name: string; type: string; price: string; image: string };

const courses: Course[] = [
  { title: 'Ballet inicial', level: 'Para empezar', details: 'Técnica · Postura · Musicalidad', image: danceImages.feet, accent: 'rose', duration: '8 semanas', lessons: 24, price: '$19' },
  { title: 'Bachata sensual', level: 'Nivel abierto', details: 'Conexión · Ritmo · Expresión', image: danceImages.class, accent: 'cream', duration: '6 semanas', lessons: 18, price: '$19' },
  { title: 'Contemporáneo', level: 'Intermedio', details: 'Movimiento · Libertad · Presencia', image: danceImages.hero, accent: 'wine', duration: '10 semanas', lessons: 30, price: '$24' },
  { title: 'Heels dance', level: 'Nivel abierto', details: 'Seguridad · Actitud · Coreografía', image: danceImages.class, accent: 'rose', duration: '5 semanas', lessons: 15, price: '$19' },
  { title: 'Jazz funk', level: 'Intermedio', details: 'Energía · Musicalidad · Flow', image: danceImages.hero, accent: 'cream', duration: '7 semanas', lessons: 21, price: '$22' },
  { title: 'Flexibilidad', level: 'Todos los niveles', details: 'Movilidad · Control · Bienestar', image: danceImages.feet, accent: 'wine', duration: '4 semanas', lessons: 12, price: '$15' },
];

const products: Product[] = [
  { name: 'Body Móvea', type: 'Danza · Negro', price: '$38', image: 'https://images.pexels.com/photos/6714618/pexels-photo-6714618.jpeg?auto=compress&cs=tinysrgb&h=650&w=940' },
  { name: 'Sudadera Movimiento', type: 'Unisex · Vino', price: '$52', image: 'https://images.pexels.com/photos/28383693/pexels-photo-28383693.jpeg?auto=compress&cs=tinysrgb&h=650&w=940' },
  { name: 'Top Móvea', type: 'Entrenamiento · Rosa', price: '$29', image: 'https://images.pexels.com/photos/35140207/pexels-photo-35140207.jpeg?auto=compress&cs=tinysrgb&h=650&w=940' },
];

const benefits = ['Clases grabadas para practicar a tu ritmo', 'Nuevas coreografías cada mes', 'Comunidad privada de bailarines', 'Correcciones y acompañamiento cercano'];

function App() {
  const [menuOpen, setMenuOpen] = useState(false);
  const [activeTab, setActiveTab] = useState('Más populares');
  const [selectedCourse, setSelectedCourse] = useState<Course | null>(null);
  const [cart, setCart] = useState<string[]>([]);
  const [cartOpen, setCartOpen] = useState(false);
  const [searchOpen, setSearchOpen] = useState(false);
  const [notice, setNotice] = useState('');

  const scrollTo = (id: string) => {
    document.getElementById(id)?.scrollIntoView({ behavior: 'smooth' });
    setMenuOpen(false);
  };
  const showNotice = (message: string) => { setNotice(message); window.setTimeout(() => setNotice(''), 2600); };
  const addToCart = (item: string) => { setCart((items) => [...items, item]); setCartOpen(true); };
  const filteredCourses = activeTab === 'Todas' ? courses : activeTab === 'Para empezar' ? courses.filter((course) => course.level.includes('empezar') || course.level.includes('Todos')) : activeTab === 'Para profundizar' ? courses.filter((course) => course.level === 'Intermedio') : courses.slice(0, 3);

  return (
    <div className="site-shell">
      <div className="topline">Baila · conecta · vive <span>Escuela online de danza consciente</span></div>
      <header className="navbar">
        <button className="brand" onClick={() => scrollTo('inicio')} aria-label="Ir al inicio"><img className="brand-logo" src={logo} alt="Móvea — baila, conecta, vive" /></button>
        <nav className={`nav-links ${menuOpen ? 'is-open' : ''}`}>
          <button onClick={() => scrollTo('cursos')}>Clases</button><button onClick={() => scrollTo('nosotros')}>Nosotros</button><button onClick={() => scrollTo('tienda')}>Ropa</button><button onClick={() => scrollTo('historias')}>Historias</button><button className="nav-cta" onClick={() => scrollTo('unete')}>Inscríbete <ArrowRight size={15} /></button>
        </nav>
        <div className="header-tools"><button onClick={() => setSearchOpen(!searchOpen)} aria-label="Buscar"><Search size={18} /></button><button onClick={() => setCartOpen(true)} aria-label="Abrir carrito" className="cart-button"><ShoppingBag size={19} />{cart.length > 0 && <b>{cart.length}</b>}</button><button className="menu-toggle" onClick={() => setMenuOpen(!menuOpen)} aria-label="Abrir menú">{menuOpen ? <X size={24} /> : <Menu size={24} />}</button></div>
      </header>
      {searchOpen && <div className="search-bar"><div><Search size={17} /><input autoFocus placeholder="Busca una clase, estilo o producto" onKeyDown={(event) => { if (event.key === 'Enter') { setSearchOpen(false); scrollTo('cursos'); } }} /><button onClick={() => setSearchOpen(false)}><X size={17} /></button></div></div>}

      <main>
        <section className="hero section-wrap" id="inicio"><div className="hero-copy"><div className="eyebrow"><span className="eyebrow-line" /> Tu espacio para moverte</div><h1>Tu pasión<br /><em>por el baile,</em><br />en un solo lugar.</h1><p className="hero-text">Aprende, mejora y disfruta del baile desde donde estés. Clases que te invitan a volver a ti.</p><div className="hero-actions"><button className="button button-dark" onClick={() => scrollTo('cursos')}>Explora las clases <ArrowDownRight size={18} /></button><button className="play-link" onClick={() => scrollTo('metodo')}><span className="play-icon"><Play size={12} fill="currentColor" /></span> Conoce Móvea</button></div><div className="hero-note"><span className="avatar-stack"><i /><i /><i /></span><span>+2.000 personas ya bailan con nosotras</span></div></div><div className="hero-visual"><div className="hero-image-wrap"><img src={danceImages.hero} alt="Bailarina en movimiento en un estudio" /></div><div className="hero-sticker"><Sparkles size={18} /><span>El baile también<br />es una forma<br /><i>de ser tú.</i></span></div><div className="hero-arch" /><div className="vertical-label">MÓVEA / 01 — DANZA CONSCIENTE</div></div></section>
        <section className="marquee"><div>BAILA <span>✦</span> CONECTA <span>✦</span> VIVE <span>✦</span> BAILA <span>✦</span> CONECTA <span>✦</span> VIVE</div></section>
        <section className="intro section-wrap" id="nosotros"><div className="section-kicker">01 / Una nueva forma de aprender</div><div className="intro-grid"><h2>El cuerpo sabe<br /><em>el camino.</em></h2><div className="intro-copy"><p>En Móvea creemos que bailar no es hacerlo perfecto. Es escucharte, habitar tu cuerpo y encontrar una manera más auténtica de expresarte.</p><button className="text-link" onClick={() => scrollTo('metodo')}>Conoce nuestra historia <ArrowRight size={16} /></button></div></div><div className="stats-row"><div><strong>2k<span>+</span></strong><small>Alumnas en movimiento</small></div><div><strong>14</strong><small>Estilos para explorar</small></div><div><strong>4.9<span>★</span></strong><small>Valoración de la comunidad</small></div><div className="stats-image"><img src={danceImages.feet} alt="Pies de una bailarina sobre el estudio" /></div></div></section>
        <section className="courses-section" id="cursos"><div className="section-wrap"><div className="courses-heading"><div><div className="section-kicker light">02 / Elige tu ritmo</div><h2>Clases para<br /><em>sentirte viva.</em></h2></div><button className="outline-button light-outline" onClick={() => setActiveTab('Todas')}>Ver todas las clases <ArrowRight size={16} /></button></div><div className="course-tabs">{['Más populares', 'Para empezar', 'Para profundizar'].map((tab) => <button key={tab} className={activeTab === tab ? 'active' : ''} onClick={() => setActiveTab(tab)}>{tab}</button>)}</div><div className="course-grid">{filteredCourses.map((course, index) => <article className={`course-card ${course.accent}`} key={course.title}><div className="course-image"><img src={course.image} alt={course.title} /><span className="course-number">0{index + 1}</span><button className="card-arrow" onClick={() => setSelectedCourse(course)} aria-label={`Ver ${course.title}`}><ArrowRight size={18} /></button></div><div className="course-info"><span>{course.level}</span><h3>{course.title}</h3><p>{course.details}</p><button className="course-link" onClick={() => setSelectedCourse(course)}>Ver programa <ArrowRight size={14} /></button></div></article>)}</div></div></section>
        <section className="method section-wrap" id="metodo"><div className="method-image"><img src={danceImages.class} alt="Grupo de mujeres bailando juntas" /><div className="image-caption">Móvea / Movimiento compartido</div></div><div className="method-copy"><div className="section-kicker">03 / Nuestro método</div><h2>Aprende a<br /><em>tu manera.</em></h2><p>Diseñamos cada clase para que avances con libertad, sin exigencias y con la inspiración de una comunidad que te acompaña.</p><ul>{benefits.map((benefit) => <li key={benefit}><span><Check size={14} /></span>{benefit}</li>)}</ul><button className="button button-wine" onClick={() => scrollTo('unete')}>Empieza a moverte <ArrowRight size={17} /></button></div></section>
        <section className="shop-section" id="tienda"><div className="section-wrap"><div className="shop-heading"><div><div className="section-kicker">04 / Móvea studio shop</div><h2>Viste lo que<br /><em>te mueve.</em></h2></div><button className="text-link" onClick={() => setCartOpen(true)}>Ver carrito <ShoppingBag size={15} /></button></div><div className="product-grid">{products.map((product) => <article className="product-card" key={product.name}><div className="product-image"><img src={product.image} alt={product.name} /><button onClick={() => addToCart(product.name)} aria-label={`Añadir ${product.name}`}><ShoppingBag size={16} /></button></div><div className="product-meta"><div><h3>{product.name}</h3><p>{product.type}</p></div><strong>{product.price}</strong></div></article>)}</div></div></section>
        <section className="testimonial-section" id="historias"><div className="quote-mark">“</div><div className="testimonial-content"><div className="stars"><Star size={15} fill="currentColor" /><Star size={15} fill="currentColor" /><Star size={15} fill="currentColor" /><Star size={15} fill="currentColor" /><Star size={15} fill="currentColor" /></div><blockquote>“Móvea me devolvió las ganas de bailar sin pensar en si lo estaba haciendo bien o mal. Ahora bailo para sentirme presente.”</blockquote><p>— Ana, alumna desde 2022</p><div className="testimonial-dots"><span className="active" /><span /><span /></div></div></section>
        <section className="join-section section-wrap" id="unete"><div className="join-inner"><div className="join-copy"><div className="section-kicker light">05 / Tu próximo paso</div><h2>Haz espacio para<br /><em>lo que te mueve.</em></h2><p>Prueba 7 días gratis y descubre una forma más tuya de bailar.</p><button className="button button-light" onClick={() => { addToCart('Membresía Móvea — prueba gratis'); showNotice('Tu prueba gratuita está lista para comenzar'); }}>Quiero empezar <ArrowRight size={17} /></button></div><div className="join-orbit"><div className="orbit-text">MOVE · FEEL · LIVE · MOVE · FEEL · LIVE · </div><span>✦</span></div></div></section>
      </main>

      <footer><div className="footer-brand"><img className="brand-logo" src={logo} alt="Móvea — baila, conecta, vive" /><p>Una comunidad para bailar,<br />conectar y vivir.</p></div><div className="footer-links"><div><b>Explora</b><button onClick={() => scrollTo('cursos')}>Clases</button><button onClick={() => scrollTo('tienda')}>Ropa</button></div><div><b>Ayuda</b><button onClick={() => showNotice('Escríbenos a hola@movea.dance')}>Contacto</button><button onClick={() => showNotice('Preguntas frecuentes disponibles muy pronto')}>Preguntas frecuentes</button></div></div><div className="footer-social"><a href="#inicio" aria-label="Instagram"><Instagram size={18} /></a><a href="#inicio" aria-label="Youtube"><Youtube size={18} /></a><span>© 2024 Móvea</span></div></footer>

      {selectedCourse && <div className="modal-backdrop" onClick={() => setSelectedCourse(null)}><div className="course-modal" onClick={(event) => event.stopPropagation()}><button className="modal-close" onClick={() => setSelectedCourse(null)} aria-label="Cerrar"><X size={20} /></button><img src={selectedCourse.image} alt={selectedCourse.title} /><div className="modal-content"><span className="section-kicker">Curso Móvea</span><h2>{selectedCourse.title}</h2><p>{selectedCourse.details}. Un recorrido guiado para que avances paso a paso, desde cualquier lugar.</p><div className="modal-details"><span><Clock3 size={15} /> {selectedCourse.duration}</span><span><Users size={15} /> {selectedCourse.lessons} clases</span></div><div className="modal-bottom"><strong>{selectedCourse.price} <small>pago único</small></strong><button className="button button-wine" onClick={() => { addToCart(selectedCourse.title); setSelectedCourse(null); }}>Inscribirme <ArrowRight size={16} /></button></div></div></div></div>}
      {cartOpen && <div className="drawer-backdrop" onClick={() => setCartOpen(false)}><aside className="cart-drawer" onClick={(event) => event.stopPropagation()}><div className="drawer-heading"><div><span className="section-kicker">Tu selección</span><h2>Carrito <small>{cart.length} artículos</small></h2></div><button onClick={() => setCartOpen(false)} aria-label="Cerrar carrito"><X size={20} /></button></div>{cart.length === 0 ? <div className="empty-cart"><ShoppingBag size={30} /><p>Tu carrito está esperando<br />algo que te mueva.</p><button className="text-link" onClick={() => { setCartOpen(false); scrollTo('cursos'); }}>Explorar clases <ArrowRight size={15} /></button></div> : <><div className="cart-items">{cart.map((item, index) => <div className="cart-item" key={`${item}-${index}`}><div><b>{item}</b><span>Acceso inmediato</span></div><strong>{item.includes('Membresía') ? 'Gratis' : 'Incluido'}</strong></div>)}</div><button className="checkout-button" onClick={() => { setCartOpen(false); showNotice('Tu inscripción está lista. Te contactaremos para continuar.'); }}>Continuar con la inscripción <ArrowRight size={17} /></button></>}</aside></div>}
      {notice && <div className="toast"><Check size={16} /> {notice}</div>}
    </div>
  );
}

export default App;
