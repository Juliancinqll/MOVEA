import { ArrowRight, Clock3, Play, Lock, CheckCircle2, ShoppingBag } from 'lucide-react';
import type { CourseWithInstructor } from '@/lib/types';
import { useRouter } from '@/lib/router';
import { formatPrice } from '@/lib/format';
import { useCart } from '@/lib/cart';
import { useState } from 'react';

export function CourseCard({
  course,
  index,
  enrolled = false,
}: {
  course: CourseWithInstructor;
  index?: number;
  enrolled?: boolean;
}) {
  const { navigate } = useRouter();
  const cart = useCart();
  const [added, setAdded] = useState(false);

  const inCart = cart.hasItem('course', course.id);

  const handleAdd = (e: React.MouseEvent) => {
    e.stopPropagation();
    if (inCart || enrolled) return;
    cart.addItem({
      item_type: 'course',
      item_id: course.id,
      title: course.title,
      price_cents: course.price_cents,
      image_url: course.image_url,
    });
    setAdded(true);
    window.setTimeout(() => setAdded(false), 1600);
  };

  const goDetail = () => navigate(`/course/${course.id}`);

  return (
    <article className="course-card" onClick={goDetail}>
      <div className="course-image">
        {course.image_url && <img src={course.image_url} alt={course.title} />}
        {typeof index === 'number' && <span className="course-number">0{index + 1}</span>}
        {enrolled && (
          <span className="badge-enrolled"><CheckCircle2 size={13} /> Comprado</span>
        )}
        <button className="card-arrow" onClick={goDetail} aria-label={`Ver ${course.title}`}>
          <ArrowRight size={18} />
        </button>
      </div>
      <div className="course-info">
        <span>{course.level} · {course.style}</span>
        <h3>{course.title}</h3>
        <p>{course.instructors?.name || 'Móvea'}</p>
        <div className="course-meta-row">
          {course.duration_text && <span className="meta-chip"><Clock3 size={12} /> {course.duration_text}</span>}
        </div>
        <div className="course-bottom-row">
          <strong>{formatPrice(course.price_cents)}</strong>
          {enrolled ? (
            <button className="course-link" onClick={goDetail}>Ver curso <ArrowRight size={14} /></button>
          ) : inCart ? (
            <span className="added-chip"><CheckCircle2 size={14} /> En el carrito</span>
          ) : (
            <button className="add-btn" onClick={handleAdd}>
              {added ? <CheckCircle2 size={15} /> : <ShoppingBag size={15} />} {added ? 'Añadido' : 'Añadir'}
            </button>
          )}
        </div>
      </div>
    </article>
  );
}

export function PlayButton({ size = 48, onClick }: { size?: number; onClick?: () => void }) {
  return (
    <button className="play-button-overlay" onClick={onClick} style={{ width: size, height: size }}>
      <Play size={size * 0.4} fill="currentColor" />
    </button>
  );
}

export function LockedLesson({ label }: { label: string }) {
  return (
    <div className="locked-lesson-hint">
      <Lock size={14} />
      <span>{label}</span>
    </div>
  );
}
