-- Fix: every signup failed with "Database error saving new user".
--
-- profiles.username is NOT NULL and UNIQUE, but handle_new_user() (the
-- on_auth_user_created trigger) never set it, so the INSERT raised
--   null value in column "username" of relation "profiles" violates not-null constraint
-- and Supabase Auth rolled back the whole signup.
--
-- The username defaults to the email's local part. Because the same local part
-- can exist at both universities (ali@ju.edu.jo, ali@hu.edu.jo), or a user may
-- already have taken it, a short suffix from the user id is appended on collision.

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  detected_university TEXT;
  base_username TEXT;
  final_username TEXT;
BEGIN
  detected_university := CASE
    WHEN NEW.email LIKE '%@ju.edu.jo' THEN 'University of Jordan'
    WHEN NEW.email LIKE '%@hu.edu.jo' THEN 'Hashemite University'
    ELSE NULL
  END;

  IF detected_university IS NULL THEN
    RETURN NEW;
  END IF;

  base_username := lower(split_part(NEW.email, '@', 1));
  IF base_username = '' THEN
    base_username := 'user';
  END IF;

  final_username := base_username;
  IF EXISTS (SELECT 1 FROM public.profiles WHERE username = final_username) THEN
    final_username := base_username || '_' || substr(replace(NEW.id::text, '-', ''), 1, 6);
  END IF;
  IF EXISTS (SELECT 1 FROM public.profiles WHERE username = final_username) THEN
    final_username := base_username || '_' || replace(NEW.id::text, '-', '');
  END IF;

  INSERT INTO public.profiles (id, email, username, university, name)
  VALUES (
    NEW.id,
    NEW.email,
    final_username,
    detected_university,
    COALESCE(
      NEW.raw_user_meta_data->>'name',
      NEW.raw_user_meta_data->>'full_name',
      split_part(NEW.email, '@', 1)
    )
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$function$;
