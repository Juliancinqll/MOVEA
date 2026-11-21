/*
# Móvea — Fix checkout() loop

The original checkout() iterated with
  FOREACH v_item IN ARRAY jsonb_array_elements(p_items)
which fails at runtime ("FOREACH expression must yield an array"), because
jsonb_array_elements() returns a set, not an array.

This version:
- iterates with FOR ... IN SELECT value FROM jsonb_array_elements(p_items)
- also accepts p_items sent as a JSON-encoded string (the React client sends
  JSON.stringify(items)); the Flutter client sends a real JSON array.
Behaviour (skip owned courses / fully-owned packages, return payload) is unchanged.
*/

CREATE OR REPLACE FUNCTION checkout(p_items jsonb)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_items jsonb := p_items;
  v_total integer := 0;
  v_purchase_id uuid;
  v_item jsonb;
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

  IF jsonb_typeof(v_items) = 'string' THEN
    v_items := (v_items #>> '{}')::jsonb;
  END IF;
  IF v_items IS NULL OR jsonb_typeof(v_items) <> 'array' THEN
    RAISE EXCEPTION 'p_items must be a JSON array';
  END IF;

  -- Pass 1: compute total and check there is something new to buy
  FOR v_item IN SELECT value FROM jsonb_array_elements(v_items)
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

  -- Pass 2: create purchase items and enrollments
  FOR v_item IN SELECT value FROM jsonb_array_elements(v_items)
  LOOP
    v_item_type := v_item->>'item_type';
    v_item_id := (v_item->>'item_id')::uuid;

    IF v_item_type = 'course' THEN
      SELECT c.price_cents INTO v_price FROM courses c WHERE c.id = v_item_id;
      IF NOT FOUND THEN CONTINUE; END IF;
      IF NOT EXISTS (SELECT 1 FROM enrollments WHERE user_id = v_user_id AND course_id = v_item_id) THEN
        INSERT INTO purchase_items (purchase_id, item_type, course_id, price_cents) VALUES (v_purchase_id, 'course', v_item_id, COALESCE(v_price, 0));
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
      INSERT INTO purchase_items (purchase_id, item_type, package_id, price_cents) VALUES (v_purchase_id, 'package', v_item_id, COALESCE(v_price, 0));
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
