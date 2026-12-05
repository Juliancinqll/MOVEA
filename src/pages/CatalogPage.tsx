import { useEffect, useMemo, useState } from 'react';
import { Search, SlidersHorizontal, X, PackageIcon } from 'lucide-react';
import { fetchCourses, fetchPackages } from '@/lib/api';
import type { CourseWithInstructor, Package as PackageType } from '@/lib/types';
import { CourseCard } from '@/components/CourseCard';
import { Spinner, ErrorState, EmptyState } from '@/components/States';
import { useRouter } from '@/lib/router';
import { formatPrice } from '@/lib/format';
import { useCart } from '@/lib/cart';

interface PackageWithCourses extends PackageType {
  courses: { id: string; title: string; image_url: string | null }[];
}

export function CatalogPage() {
  const { path, navigate } = useRouter();
  const [courses, setCourses] = useState<CourseWithInstructor[]>([]);
  const [packages, setPackages] = useState<PackageWithCourses[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [showFilters, setShowFilters] = useState(false);

  const initialQuery = useMemo(() => {
    const q = path.split('?')[1];
    if (!q) return '';
    const params = new URLSearchParams(q);
    return params.get('q') || '';
  }, [path]);

  const [search, setSearch] = useState(initialQuery);
  const [filterStyle, setFilterStyle] = useState('Todos');
  const [filterLevel, setFilterLevel] = useState('Todos');
  const [filterInstructor, setFilterInstructor] = useState('Todos');
  const [priceMax, setPriceMax] = useState(100);
  const [tab, setTab] = useState<'courses' | 'packages'>('courses');

  const load = () => {
    setLoading(true);
    setError(null);
    Promise.all([fetchCourses(), fetchPackages()]).then(([c, p]) => {
      if (c.error) setError(c.error);
      if (p.error && !c.error) setError(p.error);
      setCourses(c.data);
      setPackages(p.data as PackageWithCourses[]);
      setLoading(false);
    });
  };

  useEffect(() => { load(); }, []);
  useEffect(() => { setSearch(initialQuery); }, [initialQuery]);

  const styles = useMemo(() => ['Todos', ...new Set(courses.map((c) => c.style))], [courses]);
  const levels = useMemo(() => ['Todos', ...new Set(courses.map((c) => c.level))], [courses]);
  const instructors = useMemo(() => ['Todos', ...new Set(courses.map((c) => c.instructors?.name).filter(Boolean) as string[])], [courses]);

  const filtered = useMemo(() => {
    return courses.filter((c) => {
      if (search) {
        const q = search.toLowerCase();
        const match = c.title.toLowerCase().includes(q) || c.style.toLowerCase().includes(q) || (c.instructors?.name || '').toLowerCase().includes(q) || (c.description || '').toLowerCase().includes(q);
        if (!match) return false;
      }
      if (filterStyle !== 'Todos' && c.style !== filterStyle) return false;
      if (filterLevel !== 'Todos' && c.level !== filterLevel) return false;
      if (filterInstructor !== 'Todos' && c.instructors?.name !== filterInstructor) return false;
      if (c.price_cents / 100 > priceMax) return false;
      return true;
    });
  }, [courses, search, filterStyle, filterLevel, filterInstructor, priceMax]);

  const clearFilters = () => {
    setFilterStyle('Todos'); setFilterLevel('Todos'); setFilterInstructor('Todos'); setPriceMax(100); setSearch('');
  };

  const activeFilters = (filterStyle !== 'Todos' ? 1 : 0) + (filterLevel !== 'Todos' ? 1 : 0) + (filterInstructor !== 'Todos' ? 1 : 0) + (priceMax < 100 ? 1 : 0);

  return (
    <main className="section-wrap" style={{ padding: '50px 0 100px' }}>
      <div className="catalog-header">
        <div>
          <div className="section-kicker">Catálogo Movea</div>
          <h1 className="catalog-title">Encuentra tu<br /><em>próximo curso.</em></h1>
        </div>
      </div>

      <div className="catalog-tabs">
        <button className={tab === 'courses' ? 'active' : ''} onClick={() => setTab('courses')}>Cursos</button>
        <button className={tab === 'packages' ? 'active' : ''} onClick={() => setTab('packages')}>Paquetes</button>
      </div>

      {tab === 'courses' && (
        <>
          <div className="catalog-controls">
            <div className="search-input-wrap">
              <Search size={17} />
              <input placeholder="Busca por nombre, estilo o instructor" value={search} onChange={(e) => setSearch(e.target.value)} />
              {search && <button onClick={() => setSearch('')}><X size={15} /></button>}
            </div>
            <button className={`filter-toggle ${activeFilters > 0 ? 'has-filters' : ''}`} onClick={() => setShowFilters(!showFilters)}>
              <SlidersHorizontal size={16} /> Filtros {activeFilters > 0 && <b>{activeFilters}</b>}
            </button>
          </div>

          {showFilters && (
            <div className="filter-panel">
              <div className="filter-group">
                <label>Estilo</label>
                <div className="chip-row">
                  {styles.map((s) => <button key={s} className={`chip ${filterStyle === s ? 'active' : ''}`} onClick={() => setFilterStyle(s)}>{s}</button>)}
                </div>
              </div>
              <div className="filter-group">
                <label>Nivel</label>
                <div className="chip-row">
                  {levels.map((l) => <button key={l} className={`chip ${filterLevel === l ? 'active' : ''}`} onClick={() => setFilterLevel(l)}>{l}</button>)}
                </div>
              </div>
              <div className="filter-group">
                <label>Instructor</label>
                <div className="chip-row">
                  {instructors.map((i) => <button key={i} className={`chip ${filterInstructor === i ? 'active' : ''}`} onClick={() => setFilterInstructor(i)}>{i}</button>)}
                </div>
              </div>
              <div className="filter-group">
                <label>Precio máximo: <strong>${priceMax}</strong></label>
                <input type="range" min={10} max={100} step={5} value={priceMax} onChange={(e) => setPriceMax(Number(e.target.value))} className="price-slider" />
              </div>
              {activeFilters > 0 && <button className="text-link" onClick={clearFilters}>Limpiar filtros <X size={14} /></button>}
            </div>
          )}

          {loading ? <Spinner label="Cargando cursos..." />
           : error ? <ErrorState message={error} onRetry={load} />
           : filtered.length === 0 ? (
             <EmptyState title="No encontramos cursos" message="Prueba con otros filtros o términos de búsqueda." action={<button className="button button-wine" onClick={clearFilters}>Limpiar filtros</button>} />
           ) : (
            <>
              <p className="result-count">{filtered.length} {filtered.length === 1 ? 'curso' : 'cursos'}</p>
              <div className="course-grid">
                {filtered.map((course, i) => <CourseCard key={course.id} course={course} index={i} />)}
              </div>
            </>
          )}
        </>
      )}

      {tab === 'packages' && (
        <>
          {loading ? <Spinner label="Cargando paquetes..." />
           : error ? <ErrorState message={error} onRetry={load} />
           : packages.length === 0 ? (
             <EmptyState title="Sin paquetes disponibles" message="Vuelve pronto para encontrar ofertas especiales." />
           ) : (
            <div className="package-grid">
              {packages.map((pkg) => <PackageCard key={pkg.id} pkg={pkg} />)}
            </div>
          )}
        </>
      )}
    </main>
  );
}

function PackageCard({ pkg }: { pkg: PackageWithCourses }) {
  const cart = useCart();
  const { navigate } = useRouter();
  const [added, setAdded] = useState(false);
  const inCart = cart.hasItem('package', pkg.id);
  const totalPrice = pkg.courses.reduce((s, c) => s + 0, 0); // individual prices not loaded; show package price

  const handleAdd = () => {
    if (inCart) return;
    cart.addItem({
      item_type: 'package',
      item_id: pkg.id,
      title: pkg.title,
      price_cents: pkg.price_cents,
      image_url: pkg.image_url,
    });
    setAdded(true);
    window.setTimeout(() => setAdded(false), 1600);
  };

  return (
    <article className="package-card" onClick={() => navigate('/catalog')}>
      <div className="package-image">
        {pkg.image_url && <img src={pkg.image_url} alt={pkg.title} />}
        <span className="package-badge"><PackageIcon size={14} /> Paquete</span>
      </div>
      <div className="package-info">
        <h3>{pkg.title}</h3>
        <p>{pkg.description}</p>
        <div className="package-courses-list">
          {pkg.courses.map((c) => <span key={c.id} className="package-course-chip">{c.title}</span>)}
        </div>
        <div className="package-bottom">
          <div>
            <strong>{formatPrice(pkg.price_cents)}</strong>
            <small>{pkg.courses.length} cursos incluidos</small>
          </div>
          <button className={`add-btn ${inCart ? 'in-cart' : ''}`} onClick={(e) => { e.stopPropagation(); handleAdd(); }}>
            {inCart ? 'En carrito' : added ? 'Añadido' : 'Añadir'}
          </button>
        </div>
      </div>
    </article>
  );
}
