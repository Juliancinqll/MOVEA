import { useEffect, useState } from 'react';
import { ArrowRight, ArrowLeft, Clock3, Play, Lock, CheckCircle2, ShoppingBag, Users, Package as PackageIcon, Star } from 'lucide-react';
import { useRouter } from '@/lib/router';
import { useAuth } from '@/lib/auth';
import { useCart } from '@/lib/cart';
import { fetchCourseDetail, fetchPackages, fetchEnrolledCourseIds } from '@/lib/api';
import type { CourseWithInstructor, ModuleWithLessons, Package as PackageType } from '@/lib/types';
import { formatPrice, formatDuration, formatTotalDuration } from '@/lib/format';
import { Spinner, ErrorState } from '@/components/States';

interface PackageWithCourses extends PackageType {
  courses: { id: string; title: string }[];
}

export function CourseDetailPage({ courseId }: { courseId: string }) {
  const { navigate } = useRouter();
  const { session, profile } = useAuth();
  const cart = useCart();
  const [course, setCourse] = useState<CourseWithInstructor | null>(null);
  const [modules, setModules] = useState<ModuleWithLessons[]>([]);
  const [packages, setPackages] = useState<PackageWithCourses[]>([]);
  const [enrolledIds, setEnrolledIds] = useState<string[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [playingSample, setPlayingSample] = useState(false);
  const [added, setAdded] = useState(false);

  const load = () => {
    setLoading(true);
    setError(null);
    fetchCourseDetail(courseId).then(async ({ course, modules, error }) => {
      if (error) { setError(error); setLoading(false); return; }
      setCourse(course);
      setModules(modules);
      const { data: pkgs } = await fetchPackages();
      setPackages(pkgs as PackageWithCourses[]);
      if (session) {
        const { data: enrolled } = await fetchEnrolledCourseIds();
        setEnrolledIds(enrolled);
      }
      setLoading(false);
    });
  };

  useEffect(() => { load(); }, [courseId]);

  if (loading) return <main className="section-wrap" style={{ padding: '80px 0' }}><Spinner label="Cargando curso..." /></main>;
  if (error) return <main className="section-wrap" style={{ padding: '80px 0' }}><ErrorState message={error} onRetry={load} /></main>;
  if (!course) return null;

  const isEnrolled = enrolledIds.includes(course.id);
  const inCart = cart.hasItem('course', course.id);
  const totalSeconds = modules.reduce((sum, m) => sum + m.lessons.reduce((s, l) => s + l.duration_seconds, 0), 0);
  const totalLessons = modules.reduce((sum, m) => sum + m.lessons.length, 0);
  const freeLesson = modules.flatMap((m) => m.lessons).find((l) => l.is_free_sample);
  const relatedPackages = packages.filter((p) => p.courses.some((c) => c.id === course.id));

  const handleAdd = () => {
    if (inCart || isEnrolled) return;
    cart.addItem({ item_type: 'course', item_id: course.id, title: course.title, price_cents: course.price_cents, image_url: course.image_url });
    setAdded(true);
    window.setTimeout(() => setAdded(false), 1600);
  };

  const handleStart = () => {
    if (isEnrolled) {
      const firstLesson = modules.flatMap((m) => m.lessons)[0];
      navigate(`/learn/${course.id}${firstLesson ? `/${firstLesson.id}` : ''}`);
    } else if (session) {
      handleAdd();
    } else {
      navigate('/auth');
    }
  };

  return (
    <main>
      <div className="course-detail-hero" style={course.image_url ? { backgroundImage: `linear-gradient(180deg, #2f0b1e88, #2f0b1ecc), url(${course.image_url})` } : undefined}>
        <div className="section-wrap course-detail-hero-inner">
          <button className="back-link" onClick={() => navigate('/catalog')}><ArrowLeft size={16} /> Volver al catálogo</button>
          <span className="course-detail-style">{course.style} · {course.level}</span>
          <h1>{course.title}</h1>
          <div className="course-detail-meta">
            {course.duration_text && <span><Clock3 size={15} /> {course.duration_text}</span>}
            <span><Play size={15} /> {totalLessons} clases</span>
            <span><Clock3 size={15} /> {formatTotalDuration(totalSeconds)}</span>
            {course.instructors?.name && <span><Users size={15} /> {course.instructors.name}</span>}
          </div>
        </div>
      </div>

      <div className="section-wrap course-detail-body">
        <div className="course-detail-main">
          <section className="course-detail-section">
            <h2>Sobre el curso</h2>
            <p>{course.description}</p>
          </section>

          {course.instructors && (
            <section className="course-detail-section">
              <h2>Instructora</h2>
              <div className="instructor-block">
                {course.instructors.avatar_url && <img src={course.instructors.avatar_url} alt={course.instructors.name} className="instructor-avatar" />}
                <div>
                  <h3>{course.instructors.name}</h3>
                  {course.instructors.bio && <p>{course.instructors.bio}</p>}
                </div>
              </div>
            </section>
          )}

          {freeLesson && (
            <section className="course-detail-section">
              <h2>Clase de muestra gratuita</h2>
              <div className="sample-video-wrap">
                {playingSample ? (
                  <video src={freeLesson.video_url || undefined} controls autoPlay className="sample-video" />
                ) : (
                  <div className="sample-video-placeholder" onClick={() => setPlayingSample(true)}>
                    {course.image_url && <img src={course.image_url} alt="" />}
                    <div className="sample-play-overlay">
                      <Play size={28} fill="currentColor" />
                      <span>Ver muestra gratuita</span>
                    </div>
                  </div>
                )}
              </div>
            </section>
          )}

          <section className="course-detail-section">
            <h2>Temario del curso</h2>
            <div className="curriculum">
              {modules.map((mod, mi) => (
                <div key={mod.id} className="curriculum-module">
                  <div className="module-header">
                    <span className="module-number">Módulo {mi + 1}</span>
                    <h3>{mod.title}</h3>
                    <small>{mod.lessons.length} clases · {formatTotalDuration(mod.lessons.reduce((s, l) => s + l.duration_seconds, 0))}</small>
                  </div>
                  <div className="lesson-list">
                    {mod.lessons.map((lesson) => (
                      <div key={lesson.id} className={`lesson-row ${lesson.is_free_sample ? 'is-free' : ''} ${isEnrolled ? 'is-unlocked' : ''}`}>
                        <span className="lesson-icon">
                          {lesson.is_free_sample ? <Play size={14} fill="currentColor" /> : isEnrolled ? <Play size={14} /> : <Lock size={14} />}
                        </span>
                        <span className="lesson-title">{lesson.title}</span>
                        {lesson.is_free_sample && <span className="free-tag">Gratis</span>}
                        <span className="lesson-duration">{formatDuration(lesson.duration_seconds)}</span>
                      </div>
                    ))}
                  </div>
                </div>
              ))}
            </div>
          </section>

          {relatedPackages.length > 0 && (
            <section className="course-detail-section">
              <h2>P disponible en paquetes</h2>
              <div className="related-packages">
                {relatedPackages.map((pkg) => {
                  const inPkgCart = cart.hasItem('package', pkg.id);
                  return (
                    <div key={pkg.id} className="related-package-card">
                      <div className="related-package-top">
                        <PackageIcon size={18} />
                        <h3>{pkg.title}</h3>
                      </div>
                      <p>{pkg.courses.length} cursos incluidos</p>
                      <div className="related-package-bottom">
                        <strong>{formatPrice(pkg.price_cents)}</strong>
                        <button
                          className={`add-btn small ${inPkgCart ? 'in-cart' : ''}`}
                          onClick={() => {
                            if (inPkgCart) return;
                            cart.addItem({ item_type: 'package', item_id: pkg.id, title: pkg.title, price_cents: pkg.price_cents, image_url: pkg.image_url });
                          }}
                        >
                          {inPkgCart ? 'En carrito' : 'Añadir paquete'}
                        </button>
                      </div>
                    </div>
                  );
                })}
              </div>
            </section>
          )}
        </div>

        <aside className="course-detail-sidebar">
          <div className="purchase-card">
            <div className="purchase-price">
              <strong>{formatPrice(course.price_cents)}</strong>
              <small>pago único · acceso permanente</small>
            </div>
            {isEnrolled ? (
              <>
                <div className="enrolled-banner"><CheckCircle2 size={18} /> Ya tienes este curso</div>
                <button className="button button-wine full-width" onClick={handleStart}>Ir al curso <ArrowRight size={16} /></button>
              </>
            ) : inCart ? (
              <div className="enrolled-banner"><CheckCircle2 size={18} /> En tu carrito</div>
            ) : (
              <button className="button button-wine full-width" onClick={handleAdd}>
                {added ? <><CheckCircle2 size={16} /> Añadido</> : <><ShoppingBag size={16} /> Añadir al carrito</>}
              </button>
            )}
            <ul className="purchase-includes">
              <li><CheckCircle2 size={15} /> {totalLessons} clases en video</li>
              <li><CheckCircle2 size={15} /> Acceso permanente</li>
              <li><CheckCircle2 size={15} /> Seguimiento de progreso</li>
              {freeLesson && <li><CheckCircle2 size={15} /> Clase de muestra gratuita</li>}
            </ul>
          </div>
        </aside>
      </div>
    </main>
  );
}
