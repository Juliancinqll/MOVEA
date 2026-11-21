export type Role = 'student' | 'admin';

export interface Profile {
  id: string;
  email: string;
  display_name: string | null;
  avatar_url: string | null;
  role: Role;
  created_at: string;
}

export interface Instructor {
  id: string;
  name: string;
  bio: string | null;
  avatar_url: string | null;
  created_at: string;
}

export interface Course {
  id: string;
  title: string;
  description: string | null;
  style: string;
  level: string;
  price_cents: number;
  image_url: string | null;
  sample_video_url: string | null;
  instructor_id: string | null;
  duration_text: string | null;
  is_featured: boolean;
  sort_order: number;
  created_at: string;
}

export interface Module {
  id: string;
  course_id: string;
  title: string;
  sort_order: number;
}

export interface Lesson {
  id: string;
  module_id: string;
  title: string;
  duration_seconds: number;
  video_url: string | null;
  is_free_sample: boolean;
  sort_order: number;
}

export interface Package {
  id: string;
  title: string;
  description: string | null;
  price_cents: number;
  image_url: string | null;
  created_at: string;
}

export interface PackageCourse {
  package_id: string;
  course_id: string;
}

export interface Purchase {
  id: string;
  user_id: string;
  total_cents: number;
  status: string;
  created_at: string;
}

export interface PurchaseItem {
  id: string;
  purchase_id: string;
  item_type: 'course' | 'package';
  course_id: string | null;
  package_id: string | null;
  price_cents: number;
  created_at: string;
}

export interface Enrollment {
  id: string;
  user_id: string;
  course_id: string;
  purchase_id: string | null;
  created_at: string;
}

export interface LessonProgress {
  id: string;
  user_id: string;
  lesson_id: string;
  completed: boolean;
  position_seconds: number;
  completed_at: string | null;
  updated_at: string;
}

export interface CourseWithInstructor extends Course {
  instructors: Pick<Instructor, 'id' | 'name' | 'avatar_url'> | null;
}

export interface ModuleWithLessons extends Module {
  lessons: Lesson[];
}

export interface CartItem {
  item_type: 'course' | 'package';
  item_id: string;
  title: string;
  price_cents: number;
  image_url: string | null;
}
