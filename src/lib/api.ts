import { supabase } from './supabase';
import type { CourseWithInstructor, ModuleWithLessons, Package, Course, Instructor, Lesson } from './types';

export async function fetchCourses(): Promise<{ data: CourseWithInstructor[]; error: string | null }> {
  const { data, error } = await supabase
    .from('courses')
    .select('*, instructors(id, name, avatar_url)')
    .order('sort_order', { ascending: true });
  if (error) return { data: [], error: error.message };
  return { data: data as CourseWithInstructor[], error: null };
}

export async function fetchFeaturedCourses(): Promise<{ data: CourseWithInstructor[]; error: string | null }> {
  const { data, error } = await supabase
    .from('courses')
    .select('*, instructors(id, name, avatar_url)')
    .eq('is_featured', true)
    .order('sort_order', { ascending: true });
  if (error) return { data: [], error: error.message };
  return { data: data as CourseWithInstructor[], error: null };
}

export async function fetchCourseDetail(
  id: string
): Promise<{ course: CourseWithInstructor | null; modules: ModuleWithLessons[]; error: string | null }> {
  const { data: courseData, error: courseErr } = await supabase
    .from('courses')
    .select('*, instructors(id, name, avatar_url, bio)')
    .eq('id', id)
    .maybeSingle();
  if (courseErr) return { course: null, modules: [], error: courseErr.message };
  if (!courseData) return { course: null, modules: [], error: 'Curso no encontrado' };

  const { data: moduleData, error: modErr } = await supabase
    .from('modules')
    .select('*')
    .eq('course_id', id)
    .order('sort_order', { ascending: true });
  if (modErr) return { course: courseData as CourseWithInstructor, modules: [], error: modErr.message };

  const moduleIds = (moduleData || []).map((m) => m.id);
  let lessons: Lesson[] = [];
  if (moduleIds.length > 0) {
    const { data: lessonData } = await supabase
      .from('lessons')
      .select('*')
      .in('module_id', moduleIds)
      .order('sort_order', { ascending: true });
    lessons = (lessonData || []) as Lesson[];
  }

  const modules: ModuleWithLessons[] = (moduleData || []).map((m) => ({
    ...m,
    lessons: lessons.filter((l) => l.module_id === m.id),
  }));

  return { course: courseData as CourseWithInstructor, modules, error: null };
}

export async function fetchPackages(): Promise<{ data: (Package & { courses: Course[] })[]; error: string | null }> {
  const { data: pkgData, error: pkgErr } = await supabase.from('packages').select('*').order('created_at', { ascending: true });
  if (pkgErr) return { data: [], error: pkgErr.message };

  const { data: linkData, error: linkErr } = await supabase.from('package_courses').select('package_id, course_id');
  if (linkErr) return { data: [], error: linkErr.message };

  const courseIds = [...new Set((linkData || []).map((l) => l.course_id))];
  let courseMap: Record<string, Course> = {};
  if (courseIds.length > 0) {
    const { data: courses } = await supabase.from('courses').select('*').in('id', courseIds);
    (courses || []).forEach((c) => {
      courseMap[c.id] = c as Course;
    });
  }

  const result = (pkgData || []).map((pkg) => ({
    ...pkg,
    courses: (linkData || []).filter((l) => l.package_id === pkg.id).map((l) => courseMap[l.course_id]).filter(Boolean),
  }));

  return { data: result, error: null };
}

export async function fetchInstructors(): Promise<{ data: Instructor[]; error: string | null }> {
  const { data, error } = await supabase.from('instructors').select('*').order('created_at', { ascending: true });
  if (error) return { data: [], error: error.message };
  return { data: data as Instructor[], error: null };
}

export async function fetchEnrolledCourseIds(): Promise<{ data: string[]; error: string | null }> {
  const { data, error } = await supabase.from('enrollments').select('course_id');
  if (error) return { data: [], error: error.message };
  return { data: (data || []).map((e) => e.course_id), error: null };
}

export async function fetchLessonProgress(): Promise<{ data: Record<string, { completed: boolean; position_seconds: number }>; error: string | null }> {
  const { data, error } = await supabase.from('lesson_progress').select('lesson_id, completed, position_seconds');
  if (error) return { data: {}, error: error.message };
  const map: Record<string, { completed: boolean; position_seconds: number }> = {};
  (data || []).forEach((p) => {
    map[p.lesson_id] = { completed: p.completed, position_seconds: p.position_seconds };
  });
  return { data: map, error: null };
}

export async function upsertProgress(lessonId: string, completed: boolean, positionSeconds: number) {
  const { error } = await supabase
    .from('lesson_progress')
    .upsert(
      { lesson_id: lessonId, completed, position_seconds: positionSeconds, completed_at: completed ? new Date().toISOString() : null, updated_at: new Date().toISOString() },
      { onConflict: 'user_id,lesson_id' }
    );
  return { error: error?.message ?? null };
}

export async function checkoutCart(items: { item_type: 'course' | 'package'; item_id: string }[]) {
  const { data, error } = await supabase.rpc('checkout', { p_items: JSON.stringify(items) });
  if (error) return { data: null, error: error.message };
  return { data, error: null };
}

export async function fetchPurchases() {
  const { data: purchases, error } = await supabase
    .from('purchases')
    .select('*')
    .order('created_at', { ascending: false });
  if (error) return { data: [], error: error.message };

  const purchaseIds = (purchases || []).map((p) => p.id);
  let items: { purchase_id: string; item_type: string; course_id: string | null; package_id: string | null; price_cents: number }[] = [];
  if (purchaseIds.length > 0) {
    const { data: itemData } = await supabase
      .from('purchase_items')
      .select('purchase_id, item_type, course_id, package_id, price_cents')
      .in('purchase_id', purchaseIds);
    items = (itemData || []) as typeof items;
  }

  return { data: { purchases: purchases || [], items }, error: null };
}
