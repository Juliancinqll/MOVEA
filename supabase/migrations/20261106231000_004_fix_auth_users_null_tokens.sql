/*
# Móvea — Fix login "Database error querying schema"

Users inserted directly into auth.users via SQL (e.g. the demo accounts
alumno@movea.dance / admin@movea.dance) can end up with NULL in token columns.
Supabase Auth (GoTrue) expects empty strings there, and signing in fails with
HTTP 500 "Database error querying schema".

This sets those NULLs to ''. It is idempotent and only touches NULL values.
*/

UPDATE auth.users SET
  confirmation_token         = COALESCE(confirmation_token, ''),
  recovery_token             = COALESCE(recovery_token, ''),
  email_change_token_new     = COALESCE(email_change_token_new, ''),
  email_change_token_current = COALESCE(email_change_token_current, ''),
  email_change               = COALESCE(email_change, ''),
  phone_change               = COALESCE(phone_change, ''),
  phone_change_token         = COALESCE(phone_change_token, ''),
  reauthentication_token     = COALESCE(reauthentication_token, '')
WHERE confirmation_token IS NULL
   OR recovery_token IS NULL
   OR email_change_token_new IS NULL
   OR email_change_token_current IS NULL
   OR email_change IS NULL
   OR phone_change IS NULL
   OR phone_change_token IS NULL
   OR reauthentication_token IS NULL;

-- Make sure the admin demo account has the admin role
UPDATE public.profiles SET role = 'admin' WHERE email = 'admin@movea.dance';
