import { useEffect, useState } from 'react';
import { ArrowDownRight, ArrowRight, Check, Play, Sparkles, Star, Users, Clock3 } from 'lucide-react';
import { useRouter } from '@/lib/router';
import { fetchFeaturedCourses, fetchCourses } from '@/lib/api';
import type { CourseWithInstructor } from '@/lib/types';
import { CourseCard } from '@/components/CourseCard';
import { Spinner } from '@/components/States';
import { formatPrice } from '@/lib/format';

const danceImages = {
  hero: 'https://images.pexels.com/photos/8463037/pexels-photo-8463037.jpeg?auto=compress&cs=tinysrgb&h=650&w=940',
  feet: 'https://images.pexels.com/photos/8281148/pexels-photo-8281148.jpeg?auto=compress&cs=tinysrgb&h=650&w=940',
  class: 'https://images.pexels.com/photos/6926734/pexels-photo-6926734.jpeg?auto=compress&cs=tinysrgb&h=650&w=940',
};

const benefits = ['Clases grabadas para practicar a tu ritmo', 'Nuevas coreografías cada mes', 'Comunidad privada de bailarines', 'Correcciones y acompañamiento cercano'];

export function HomePage() {
  const { navigate } = useRouter();
  const [featured, setFeatured] = useState<CourseWithInstructor[]>([]);
  const [allCourses, setAllCourses] = useState<CourseWithInstructor[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    Promise.all([fetchFeaturedCourses(), fetchCourses()]).then(([f, a]) => {
      setFeatured(f.data);
      setAllCourses(a.data);
      setLoading(false);
    });
  }, []);

  const scrollTo = (id: string) => document.getElementById(id)?.scrollIntoView({ behavior: 'smooth' });

  return (
    <main>
      <section className="hero section-wrap" id="inicio">
        <div className="hero-copy">
          <div className="eyebrow"><span className="eyebrow-line" /> Tu espacio para moverte</div>
          <h1>Tu pasión<br /><em>por el baile,</em><br />en un solo lugar.</h1>
          <p className="hero-text">Aprende, mejora y disfruta del baile desde donde estés. Clases que te invitan a volver a ti.</p>
          <div className="hero-actions">
            <button className="button button-dark" onClick={() => navigate('/catalog')}>Explora las clases <ArrowDownRight size={18} /></button>
            <button className="play-link" onClick={() => scrollTo('metodo')}><span className="play-icon"><Play size={12} fill="currentColor" /></span> Conoce Movea</button>
          </div>
          <div className="hero-note">
            <span className="avatar-stack"><i /><i /><i /></span>
            <span>+2.000 personas ya bailan con nosotras</span>
          </div>
        </div>
        <div className="hero-visual">
          <div className="hero-image-wrap"><img src={danceImages.hero} alt="Bailarina en movimiento en un estudio" /></div>
          <div className="hero-sticker"><Sparkles size={18} /><span>El baile también<br />es una forma<br /><i>de ser tú.</i></span></div>
          <div className="hero-arch" />
          <div className="vertical-label">Movea / 01 — DANZA CONSCIENTE</div>
        </div>
      </section>

      <section className="marquee"><div>BAILA <span>✦</span> CONECTA <span>✦</span> VIVE <span>✦</span> BAILA <span>✦</span> CONECTA <span>✦</span> VIVE</div></section>

      <section className="intro section-wrap" id="nosotros">
        <div className="section-kicker">01 / Una nueva forma de aprender</div>
        <div className="intro-grid">
          <h2>El cuerpo sabe<br /><em>el camino.</em></h2>
          <div className="intro-copy">
            <p>En Movea creemos que bailar no es hacerlo perfecto. Es escucharte, habitar tu cuerpo y encontrar una manera más auténtica de expresarte.</p>
            <button className="text-link" onClick={() => scrollTo('metodo')}>Conoce nuestra historia <ArrowRight size={16} /></button>
          </div>
        </div>
        <div className="stats-row">
          <div><strong>2k<span>+</span></strong><small>Alumnas en movimiento</small></div>
          <div><strong>14</strong><small>Estilos para explorar</small></div>
          <div><strong>4.9<span>★</span></strong><small>Valoración de la comunidad</small></div>
          <div className="stats-image"><img src={danceImages.feet} alt="Pies de una bailarina sobre el estudio" /></div>
        </div>
      </section>

      {loading ? (
        <Spinner label="Cargando clases destacadas..." />
      ) : (
        <section className="courses-section" id="cursos">
          <div className="section-wrap">
            <div className="courses-heading">
              <div>
                <div className="section-kicker light">02 / Elige tu ritmo</div>
                <h2>Clases para<br /><em>sentirte viva.</em></h2>
              </div>
              <button className="outline-button light-outline" onClick={() => navigate('/catalog')}>Ver todas las clases <ArrowRight size={16} /></button>
            </div>
            <div className="course-grid">
              {featured.slice(0, 3).map((course, i) => (
                <CourseCard key={course.id} course={course} index={i} />
              ))}
            </div>
          </div>
        </section>
      )}

      <section className="method section-wrap" id="metodo">
        <div className="method-image">
          <img src={danceImages.class} alt="Grupo de mujeres bailando juntas" />
          <div className="image-caption">Movea / Movimiento compartido</div>
        </div>
        <div className="method-copy">
          <div className="section-kicker">03 / Nuestro método</div>
          <h2>Aprende a<br /><em>tu manera.</em></h2>
          <p>Diseñamos cada clase para que avances con libertad, sin exigencias y con la inspiración de una comunidad que te acompaña.</p>
          <ul>{benefits.map((b) => <li key={b}><span><Check size={14} /></span>{b}</li>)}</ul>
          <button className="button button-wine" onClick={() => navigate('/catalog')}>Explorar el catálogo <ArrowRight size={17} /></button>
        </div>
      </section>

      {!loading && allCourses.length > 3 && (
        <section className="section-wrap" style={{ padding: '60px 0 40px' }}>
          <div className="courses-heading">
            <div>
              <div className="section-kicker">04 / Catálogo completo</div>
              <h2 className="intro-h2">Todos los<br /><em>cursos.</em></h2>
            </div>
            <button className="text-link" onClick={() => navigate('/catalog')}>Ver catálogo <ArrowRight size={16} /></button>
          </div>
          <div className="course-grid" style={{ marginTop: '40px' }}>
            {allCourses.slice(0, 6).map((course, i) => (
              <CourseCard key={course.id} course={course} index={i} />
            ))}
          </div>
        </section>
      )}

      <section className="testimonial-section" id="historias">
        <div className="quote-mark">"</div>
        <div className="testimonial-content">
          <div className="stars"><Star size={15} fill="currentColor" /><Star size={15} fill="currentColor" /><Star size={15} fill="currentColor" /><Star size={15} fill="currentColor" /><Star size={15} fill="currentColor" /></div>
          <blockquote>"Movea me devolvió las ganas de bailar sin pensar en si lo estaba haciendo bien o mal. Ahora bailo para sentirme presente."</blockquote>
          <p>— Ana, alumna desde 2022</p>
        </div>
      </section>

      <section className="join-section section-wrap" id="unete">
        <div className="join-inner">
          <div className="join-copy">
            <div className="section-kicker light">05 / Tu próximo paso</div>
            <h2>Haz espacio para<br /><em>lo que te mueve.</em></h2>
            <p>Descubre una forma más tuya de bailar. Explora el catálogo y encuentra el curso que te espera.</p>
            <button className="button button-light" onClick={() => navigate('/catalog')}>Explorar clases <ArrowRight size={17} /></button>
          </div>
          <div className="join-orbit"><div className="orbit-text">MOVE · FEEL · LIVE · MOVE · FEEL · LIVE · </div><span>✦</span></div>
        </div>
      </section>
    </main>
  );
}

export { formatPrice };
export type { CourseWithInstructor };
