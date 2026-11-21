/*
# Móvea — Dance course platform schema

Creates the full data model for an online dance school: user profiles (student/admin),
instructors, courses with modules and lessons, packages that bundle courses, purchases,
enrollments, and per-lesson progress tracking.

## Tables
- profiles: extends auth.users with display name, avatar, and role (student/admin). Auto-created via trigger on signup.
- instructors: dance instructors shown in the catalog. Admin-managed.
- courses: a course has a style, level, price, image, sample video, and belongs to an instructor.
- modules: a course contains ordered modules.
- lessons: a module contains ordered lessons; each lesson has a video URL and an is_free_sample flag.
- packages: a bundle of several courses sold together at a package price.
- package_courses: join table between packages and courses.
- purchases: a completed (simulated) payment record for a user.
- purchase_items: line items within a purchase (course or package).
- enrollments: which courses a user has unlocked (either directly or via a package). Unique per user+course.
- lesson_progress: per-user, per-lesson completion flag and playback position.

## Security
- RLS enabled on every table.
- Catalog tables (instructors, courses, modules, lessons, packages, package_courses) are publicly readable (anon + authenticated) so visitors can browse without signing in. Writes are admin-only via the is_admin() helper.
- profiles: a user reads and updates only their own row; the role column is not user-updatable (column-level grant).
- purchases + purchase_items: owner-scoped SELECT.
- enrollments: owner-scoped SELECT.
- lesson_progress: owner-scoped CRUD.
- A SECURITY DEFINER checkout() function atomically creates a purchase, expands packages into course enrollments, skips already-enrolled courses (preventing duplicate purchases), and returns the new purchase id. Only EXECUTE is granted to authenticated.

## Notes
- is_admin() is a STABLE helper that checks the caller's own profile role.
- handle_new_user() trigger auto-creates a student profile after signup.
*/

-- Profiles (must exist before is_admin())
CREATE TABLE IF NOT EXISTS profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL,
  display_name text,
  avatar_url text,
  role text NOT NULL DEFAULT 'student' CHECK (role IN ('student','admin')),
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON profiles TO authenticated;
GRANT UPDATE (display_name, avatar_url) ON profiles TO authenticated;

-- Instructors
CREATE TABLE IF NOT EXISTS instructors (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL,
  bio text,
  avatar_url text,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE instructors ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON instructors TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON instructors TO authenticated;

-- Courses
CREATE TABLE IF NOT EXISTS courses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  style text NOT NULL DEFAULT 'General',
  level text NOT NULL DEFAULT 'Todos los niveles',
  price_cents integer NOT NULL DEFAULT 0,
  image_url text,
  sample_video_url text,
  instructor_id uuid REFERENCES instructors(id) ON DELETE SET NULL,
  duration_text text,
  is_featured boolean NOT NULL DEFAULT false,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE courses ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON courses TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON courses TO authenticated;

-- Modules
CREATE TABLE IF NOT EXISTS modules (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id uuid NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  title text NOT NULL,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE modules ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON modules TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON modules TO authenticated;

-- Lessons
CREATE TABLE IF NOT EXISTS lessons (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  module_id uuid NOT NULL REFERENCES modules(id) ON DELETE CASCADE,
  title text NOT NULL,
  duration_seconds integer NOT NULL DEFAULT 0,
  video_url text,
  is_free_sample boolean NOT NULL DEFAULT false,
  sort_order integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE lessons ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON lessons TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON lessons TO authenticated;

-- Packages
CREATE TABLE IF NOT EXISTS packages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  price_cents integer NOT NULL DEFAULT 0,
  image_url text,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE packages ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON packages TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON packages TO authenticated;

-- Package <-> Course join
CREATE TABLE IF NOT EXISTS package_courses (
  package_id uuid NOT NULL REFERENCES packages(id) ON DELETE CASCADE,
  course_id uuid NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  PRIMARY KEY (package_id, course_id)
);
ALTER TABLE package_courses ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON package_courses TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON package_courses TO authenticated;

-- Purchases
CREATE TABLE IF NOT EXISTS purchases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  total_cents integer NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'completed',
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE purchases ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON purchases TO authenticated;

-- Purchase items
CREATE TABLE IF NOT EXISTS purchase_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  purchase_id uuid NOT NULL REFERENCES purchases(id) ON DELETE CASCADE,
  item_type text NOT NULL CHECK (item_type IN ('course','package')),
  course_id uuid REFERENCES courses(id) ON DELETE SET NULL,
  package_id uuid REFERENCES packages(id) ON DELETE SET NULL,
  price_cents integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE purchase_items ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON purchase_items TO authenticated;

-- Enrollments
CREATE TABLE IF NOT EXISTS enrollments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id uuid NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  purchase_id uuid REFERENCES purchases(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, course_id)
);
ALTER TABLE enrollments ENABLE ROW LEVEL SECURITY;
GRANT SELECT ON enrollments TO authenticated;

-- Lesson progress
CREATE TABLE IF NOT EXISTS lesson_progress (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL DEFAULT auth.uid() REFERENCES auth.users(id) ON DELETE CASCADE,
  lesson_id uuid NOT NULL REFERENCES lessons(id) ON DELETE CASCADE,
  completed boolean NOT NULL DEFAULT false,
  position_seconds integer NOT NULL DEFAULT 0,
  completed_at timestamptz,
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, lesson_id)
);
ALTER TABLE lesson_progress ENABLE ROW LEVEL SECURITY;
GRANT SELECT, INSERT, UPDATE, DELETE ON lesson_progress TO authenticated;

-- Helper: is the current user an admin?
CREATE OR REPLACE FUNCTION is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT EXISTS (SELECT 1 FROM profiles WHERE id = auth.uid() AND role = 'admin');
$$;
REVOKE EXECUTE ON FUNCTION is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION is_admin() TO authenticated;

-- Profile policies (after is_admin exists)
DROP POLICY IF EXISTS "select_own_profile" ON profiles;
CREATE POLICY "select_own_profile" ON profiles FOR SELECT TO authenticated USING (auth.uid() = id OR is_admin());
DROP POLICY IF EXISTS "update_own_profile" ON profiles;
CREATE POLICY "update_own_profile" ON profiles FOR UPDATE TO authenticated USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

-- Instructor policies
DROP POLICY IF EXISTS "read_instructors" ON instructors;
CREATE POLICY "read_instructors" ON instructors FOR SELECT TO anon, authenticated USING (true);
DROP POLICY IF EXISTS "admin_write_instructors" ON instructors;
CREATE POLICY "admin_write_instructors" ON instructors FOR INSERT TO authenticated WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_update_instructors" ON instructors;
CREATE POLICY "admin_update_instructors" ON instructors FOR UPDATE TO authenticated USING (is_admin()) WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_delete_instructors" ON instructors;
CREATE POLICY "admin_delete_instructors" ON instructors FOR DELETE TO authenticated USING (is_admin());

-- Course policies
DROP POLICY IF EXISTS "read_courses" ON courses;
CREATE POLICY "read_courses" ON courses FOR SELECT TO anon, authenticated USING (true);
DROP POLICY IF EXISTS "admin_write_courses" ON courses;
CREATE POLICY "admin_write_courses" ON courses FOR INSERT TO authenticated WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_update_courses" ON courses;
CREATE POLICY "admin_update_courses" ON courses FOR UPDATE TO authenticated USING (is_admin()) WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_delete_courses" ON courses;
CREATE POLICY "admin_delete_courses" ON courses FOR DELETE TO authenticated USING (is_admin());

-- Module policies
DROP POLICY IF EXISTS "read_modules" ON modules;
CREATE POLICY "read_modules" ON modules FOR SELECT TO anon, authenticated USING (true);
DROP POLICY IF EXISTS "admin_write_modules" ON modules;
CREATE POLICY "admin_write_modules" ON modules FOR INSERT TO authenticated WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_update_modules" ON modules;
CREATE POLICY "admin_update_modules" ON modules FOR UPDATE TO authenticated USING (is_admin()) WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_delete_modules" ON modules;
CREATE POLICY "admin_delete_modules" ON modules FOR DELETE TO authenticated USING (is_admin());

-- Lesson policies
DROP POLICY IF EXISTS "read_lessons" ON lessons;
CREATE POLICY "read_lessons" ON lessons FOR SELECT TO anon, authenticated USING (true);
DROP POLICY IF EXISTS "admin_write_lessons" ON lessons;
CREATE POLICY "admin_write_lessons" ON lessons FOR INSERT TO authenticated WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_update_lessons" ON lessons;
CREATE POLICY "admin_update_lessons" ON lessons FOR UPDATE TO authenticated USING (is_admin()) WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_delete_lessons" ON lessons;
CREATE POLICY "admin_delete_lessons" ON lessons FOR DELETE TO authenticated USING (is_admin());

-- Package policies
DROP POLICY IF EXISTS "read_packages" ON packages;
CREATE POLICY "read_packages" ON packages FOR SELECT TO anon, authenticated USING (true);
DROP POLICY IF EXISTS "admin_write_packages" ON packages;
CREATE POLICY "admin_write_packages" ON packages FOR INSERT TO authenticated WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_update_packages" ON packages;
CREATE POLICY "admin_update_packages" ON packages FOR UPDATE TO authenticated USING (is_admin()) WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_delete_packages" ON packages;
CREATE POLICY "admin_delete_packages" ON packages FOR DELETE TO authenticated USING (is_admin());

-- Package-course policies
DROP POLICY IF EXISTS "read_package_courses" ON package_courses;
CREATE POLICY "read_package_courses" ON package_courses FOR SELECT TO anon, authenticated USING (true);
DROP POLICY IF EXISTS "admin_write_package_courses" ON package_courses;
CREATE POLICY "admin_write_package_courses" ON package_courses FOR INSERT TO authenticated WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_update_package_courses" ON package_courses;
CREATE POLICY "admin_update_package_courses" ON package_courses FOR UPDATE TO authenticated USING (is_admin()) WITH CHECK (is_admin());
DROP POLICY IF EXISTS "admin_delete_package_courses" ON package_courses;
CREATE POLICY "admin_delete_package_courses" ON package_courses FOR DELETE TO authenticated USING (is_admin());

-- Purchase policies
DROP POLICY IF EXISTS "select_own_purchases" ON purchases;
CREATE POLICY "select_own_purchases" ON purchases FOR SELECT TO authenticated USING (auth.uid() = user_id);

-- Purchase-item policies
DROP POLICY IF EXISTS "select_own_purchase_items" ON purchase_items;
CREATE POLICY "select_own_purchase_items" ON purchase_items FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM purchases p WHERE p.id = purchase_id AND p.user_id = auth.uid()));

-- Enrollment policies
DROP POLICY IF EXISTS "select_own_enrollments" ON enrollments;
CREATE POLICY "select_own_enrollments" ON enrollments FOR SELECT TO authenticated USING (auth.uid() = user_id);

-- Lesson-progress policies
DROP POLICY IF EXISTS "select_own_progress" ON lesson_progress;
CREATE POLICY "select_own_progress" ON lesson_progress FOR SELECT TO authenticated USING (auth.uid() = user_id);
DROP POLICY IF EXISTS "insert_own_progress" ON lesson_progress;
CREATE POLICY "insert_own_progress" ON lesson_progress FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "update_own_progress" ON lesson_progress;
CREATE POLICY "update_own_progress" ON lesson_progress FOR UPDATE TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
DROP POLICY IF EXISTS "delete_own_progress" ON lesson_progress;
CREATE POLICY "delete_own_progress" ON lesson_progress FOR DELETE TO authenticated USING (auth.uid() = user_id);

-- Checkout function: atomically creates a purchase + enrollments from a list of cart items.
-- Skips courses the user already owns (prevents duplicate purchases).
-- Skips packages whose courses are all already owned.
CREATE OR REPLACE FUNCTION checkout(p_items jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_total integer := 0;
  v_purchase_id uuid;
  v_item jsonb;
  v_course_id uuid;
  v_price integer;
  v_item_type text;
  v_item_id uuid;
  v_enrolled uuid[] := '{}';
  v_has_new boolean := false;
  v_pkg_all_owned boolean;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  FOREACH v_item IN ARRAY jsonb_array_elements(p_items)
  LOOP
    v_item_type := v_item->>'item_type';
    v_item_id := (v_item->>'item_id')::uuid;

    IF v_item_type = 'course' THEN
      SELECT c.price_cents INTO v_price FROM courses c WHERE c.id = v_item_id;
      IF NOT FOUND THEN CONTINUE; END IF;
      IF NOT EXISTS (SELECT 1 FROM enrollments WHERE user_id = v_user_id AND course_id = v_item_id) THEN
        v_total := v_total + COALESCE(v_price, 0);
        v_enrolled := array_append(v_enrolled, v_item_id);
        v_has_new := true;
      END IF;
    ELSIF v_item_type = 'package' THEN
      SELECT p.price_cents INTO v_price FROM packages p WHERE p.id = v_item_id;
      IF NOT FOUND THEN CONTINUE; END IF;
      SELECT NOT EXISTS (
        SELECT 1 FROM package_courses pc
        WHERE pc.package_id = v_item_id
        AND NOT EXISTS (SELECT 1 FROM enrollments e WHERE e.user_id = v_user_id AND e.course_id = pc.course_id)
      ) INTO v_pkg_all_owned;
      IF v_pkg_all_owned THEN CONTINUE; END IF;
      v_total := v_total + COALESCE(v_price, 0);
      v_has_new := true;
    END IF;
  END LOOP;

  IF NOT v_has_new THEN
    RETURN jsonb_build_object('purchase_id', null, 'total_cents', 0, 'enrolled_course_ids', '[]'::jsonb, 'message', 'Ya tienes todos los cursos seleccionados');
  END IF;

  INSERT INTO purchases (user_id, total_cents, status) VALUES (v_user_id, v_total, 'completed') RETURNING id INTO v_purchase_id;

  FOREACH v_item IN ARRAY jsonb_array_elements(p_items)
  LOOP
    v_item_type := v_item->>'item_type';
    v_item_id := (v_item->>'item_id')::uuid;

    IF v_item_type = 'course' THEN
      SELECT c.price_cents INTO v_price FROM courses c WHERE c.id = v_item_id;
      IF NOT FOUND THEN CONTINUE; END IF;
      IF NOT EXISTS (SELECT 1 FROM enrollments WHERE user_id = v_user_id AND course_id = v_item_id) THEN
        INSERT INTO purchase_items (purchase_id, item_type, course_id, price_cents) VALUES (v_purchase_id, 'course', v_item_id, COALESCE(v_price,0));
        INSERT INTO enrollments (user_id, course_id, purchase_id) VALUES (v_user_id, v_item_id, v_purchase_id) ON CONFLICT DO NOTHING;
      END IF;
    ELSIF v_item_type = 'package' THEN
      SELECT p.price_cents INTO v_price FROM packages p WHERE p.id = v_item_id;
      IF NOT FOUND THEN CONTINUE; END IF;
      SELECT NOT EXISTS (
        SELECT 1 FROM package_courses pc
        WHERE pc.package_id = v_item_id
        AND NOT EXISTS (SELECT 1 FROM enrollments e WHERE e.user_id = v_user_id AND e.course_id = pc.course_id)
      ) INTO v_pkg_all_owned;
      IF v_pkg_all_owned THEN CONTINUE; END IF;
      INSERT INTO purchase_items (purchase_id, item_type, package_id, price_cents) VALUES (v_purchase_id, 'package', v_item_id, COALESCE(v_price,0));
      INSERT INTO enrollments (user_id, course_id, purchase_id)
        SELECT v_user_id, pc.course_id, v_purchase_id FROM package_courses pc WHERE pc.package_id = v_item_id
        ON CONFLICT DO NOTHING;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('purchase_id', v_purchase_id, 'total_cents', v_total, 'enrolled_course_ids', to_jsonb(v_enrolled));
END;
$$;
REVOKE EXECUTE ON FUNCTION checkout(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION checkout(jsonb) TO authenticated;

-- Auto-create a student profile on signup
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO profiles (id, email, display_name, role)
  VALUES (NEW.id, NEW.email, COALESCE(NEW.raw_user_meta_data->>'display_name', split_part(NEW.email, '@', 1)), 'student');
  RETURN NEW;
END;
$$;
REVOKE EXECUTE ON FUNCTION handle_new_user() FROM PUBLIC, anon;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- Indexes
CREATE INDEX IF NOT EXISTS idx_modules_course ON modules(course_id);
CREATE INDEX IF NOT EXISTS idx_lessons_module ON lessons(module_id);
CREATE INDEX IF NOT EXISTS idx_enrollments_user ON enrollments(user_id);
CREATE INDEX IF NOT EXISTS idx_lesson_progress_user ON lesson_progress(user_id);
CREATE INDEX IF NOT EXISTS idx_purchases_user ON purchases(user_id);
CREATE INDEX IF NOT EXISTS idx_package_courses_pkg ON package_courses(package_id);
CREATE INDEX IF NOT EXISTS idx_courses_style ON courses(style);
CREATE INDEX IF NOT EXISTS idx_courses_level ON courses(level);
