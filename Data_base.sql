-- ============================================================================
-- ETHIO CONCEPT CENTER (Grade 9–12) — COMPLETE ZERO-COST DATABASE SCHEMA
-- Architecture:
--   * Unified `students` table (Register + Login + Device Lock + Subscriptions)
--   * Lightweight `payment_submissions` (Telegram metadata only, 0 storage cost)
--   * `learning_contents` & `questions` storing Hugging Face Private URLs/paths
--   * Strict RLS + SECURITY DEFINER RPCs
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ============================================================================
-- TABLE 1: `students`
-- PURPOSE:
--   Single unified table storing ALL per-student state:
--   1) Registration profile (phone, name, grade, stream, location)
--   2) Login security (salted SHA-256 hash, active/admin flags)
--   3) Strict Single-Device Lock (active_session_token, active_device_id)
--   4) Rental / Package System:
--      - `pending_packages` (jsonb): Approved via Telegram, waiting for student
--         to click "Start Your Package" before countdown begins!
--      - `unlocked_packages` (text[]): Currently activated package IDs
--      - `package_expiries` (jsonb): Exact UTC expiry timestamp per package ID
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.students (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  phone_number text UNIQUE NOT NULL,
  full_name text NOT NULL,
  grade integer NOT NULL DEFAULT 9 CHECK (grade BETWEEN 9 AND 12),
  stream text NOT NULL DEFAULT 'General',
  location text,
  password_salt text NOT NULL DEFAULT '',
  password_hash text NOT NULL DEFAULT '',
  active_session_token text,
  active_device_id text,
  last_login_at timestamptz,
  is_active boolean NOT NULL DEFAULT true,
  is_admin boolean NOT NULL DEFAULT false,
  unlocked_packages text[] NOT NULL DEFAULT '{}'::text[],
  package_expiries jsonb NOT NULL DEFAULT '{}'::jsonb,
  pending_packages jsonb NOT NULL DEFAULT '{}'::jsonb,
  subscription_activated_at timestamptz,
  subscription_expires_at timestamptz,
  last_package_update timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.students ADD COLUMN IF NOT EXISTS location text;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS password_salt text NOT NULL DEFAULT '';
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS password_hash text NOT NULL DEFAULT '';
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS active_session_token text;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS active_device_id text;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS last_login_at timestamptz;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS is_admin boolean NOT NULL DEFAULT false;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS unlocked_packages text[] NOT NULL DEFAULT '{}'::text[];
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS package_expiries jsonb NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS pending_packages jsonb NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS subscription_activated_at timestamptz;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS subscription_expires_at timestamptz;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS last_package_update timestamptz;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS created_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

CREATE INDEX IF NOT EXISTS idx_students_phone ON public.students (phone_number);

COMMENT ON TABLE public.students IS
  'Unified student table: registration, login credentials, single-device session lock, pending ready-to-start packages, and active per-package expiries.';


-- ============================================================================
-- TABLE 2: `payment_submissions`
-- PURPOSE:
--   Lightweight receipt submission log. Receipt screenshots are sent to Admin
--   Telegram Bot via Cloudflare Worker (0 bytes stored in Supabase Storage).
--   Stores only `telegram_file_id`, `telegram_message_id`, selected package ID,
--   and requested `duration_minutes` (e.g., 120 = 2h, 10080 = 7d, 525600 = 1y).
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.payment_submissions (
  id text PRIMARY KEY DEFAULT gen_random_uuid()::text,
  user_phone text NOT NULL,
  student_name text NOT NULL DEFAULT '',
  grade integer NOT NULL DEFAULT 9,
  package_type text NOT NULL,
  duration_minutes integer NOT NULL DEFAULT 525600,
  payment_method text NOT NULL DEFAULT 'telegram_receipt',
  transaction_ref text NOT NULL DEFAULT '',
  telegram_file_id text,
  telegram_message_id bigint,
  receipt_image_url text,
  amount_paid numeric NOT NULL DEFAULT 0,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  submitted_at timestamptz NOT NULL DEFAULT now(),
  verified_at timestamptz,
  admin_notes text
);

ALTER TABLE public.payment_submissions ADD COLUMN IF NOT EXISTS duration_minutes integer NOT NULL DEFAULT 525600;
ALTER TABLE public.payment_submissions ADD COLUMN IF NOT EXISTS telegram_file_id text;
ALTER TABLE public.payment_submissions ADD COLUMN IF NOT EXISTS telegram_message_id bigint;
ALTER TABLE public.payment_submissions ADD COLUMN IF NOT EXISTS verified_at timestamptz;
ALTER TABLE public.payment_submissions ADD COLUMN IF NOT EXISTS admin_notes text;

CREATE INDEX IF NOT EXISTS idx_payment_submissions_phone
  ON public.payment_submissions (user_phone, submitted_at DESC);

COMMENT ON TABLE public.payment_submissions IS
  'Lightweight payment receipt log linked to Telegram Bot file_id/message_id (zero Supabase image storage).';


-- ============================================================================
-- TABLE 3: `learning_contents`
-- PURPOSE:
--   Stores metadata & Hugging Face Private Dataset links/paths for:
--   * Curriculum Videos (`content_type = ''video''`)
--   * Short Note PDFs (`content_type = ''short_note''`)
--   * How-To-Start & Motivation Videos (`content_type IN (''how_to_start'', ''motivation'', ''app_tutorial'')`)
--   Note: Heavy MP4s and PDFs live in Hugging Face Private Dataset; this table
--         holds only small text metadata & URLs to keep Supabase egress near 0.
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.learning_contents (
  id text PRIMARY KEY DEFAULT gen_random_uuid()::text,
  content_type text NOT NULL DEFAULT 'video',
  video_type text NOT NULL DEFAULT 'curriculum',
  grade integer NOT NULL DEFAULT 9,
  subject text NOT NULL DEFAULT '',
  unit_number integer NOT NULL DEFAULT 1,
  part_number integer NOT NULL DEFAULT 1,
  title text NOT NULL,
  description text,
  summary text,
  -- Media & Hugging Face Private Dataset links
  pdf_url text,
  video_url text,
  play_link text,
  download_url text,
  storage_path text,
  youtube_video_id text,
  thumbnail_url text,
  cover_image_url text,
  duration_text text DEFAULT '15 mins',
  order_index integer NOT NULL DEFAULT 1,
  is_active boolean NOT NULL DEFAULT true,
  -- Legacy optional fields kept nullable for compatibility
  price_plan_html text,
  bank_account_info text,
  telegram_admin_url text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS video_type text NOT NULL DEFAULT 'curriculum';
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS summary text;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS pdf_url text;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS video_url text;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS play_link text;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS download_url text;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS storage_path text;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS youtube_video_id text;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS thumbnail_url text;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS cover_image_url text;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS duration_text text DEFAULT '15 mins';
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS order_index integer NOT NULL DEFAULT 1;
ALTER TABLE public.learning_contents ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;

CREATE INDEX IF NOT EXISTS idx_learning_contents_lookup
  ON public.learning_contents (content_type, grade, subject, unit_number, order_index)
  WHERE is_active = true;

COMMENT ON TABLE public.learning_contents IS
  'Unified catalog for Video Lessons, Short Note PDFs, Tutorials, and Motivation videos pointing to Hugging Face Private Dataset files.';


-- ============================================================================
-- TABLE 4: `questions`
-- PURPOSE:
--   Unified Question Bank for:
--   1) Unit Practice Mode (`question_category = ''practice''`)
--      Supports: multiple_choice, true_false, blank_space, matching
--   2) Unit Exam Mode (`question_category = ''exam''`)
--   3) Grade 12 National Entrance Exam (`question_category = ''entrance_12''`,
--      separated cleanly by `stream`: ''Natural'' vs ''Social'')
--   Note: Any question diagram/image (`question_image_url`) points to Hugging Face!
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.questions (
  id text PRIMARY KEY DEFAULT gen_random_uuid()::text,
  unit_id text,
  question_category text NOT NULL DEFAULT 'practice' CHECK (question_category IN ('practice', 'exam', 'entrance_12')),
  stream text NOT NULL DEFAULT 'General',
  grade integer NOT NULL DEFAULT 9 CHECK (grade BETWEEN 9 AND 12),
  subject text NOT NULL,
  unit_number integer NOT NULL DEFAULT 1,
  question_number integer NOT NULL DEFAULT 1,
  order_index integer NOT NULL DEFAULT 1,
  question_type text NOT NULL DEFAULT 'multiple_choice' CHECK (question_type IN ('multiple_choice', 'true_false', 'blank_space', 'matching')),
  question_text text NOT NULL,
  question_image_url text,
  -- Multiple Choice options JSONB array: [{"key":"A","text":"...","is_correct":true}, ...]
  options jsonb NOT NULL DEFAULT '[]'::jsonb,
  -- Optional flat columns for quick CSV/Excel import
  option_a text,
  option_b text,
  option_c text,
  option_d text,
  correct_answer text,
  -- True/False support
  correct_boolean boolean,
  -- Blank Space support
  blank_answer text,
  accepted_answers jsonb NOT NULL DEFAULT '[]'::jsonb,
  case_sensitive boolean NOT NULL DEFAULT false,
  -- Matching support: [{"left":"...","right":"..."}]
  matching_pairs jsonb NOT NULL DEFAULT '[]'::jsonb,
  -- Explanations & Exam metadata
  explanation text,
  hint text,
  year text,
  exam_category text,
  time_limit_seconds integer NOT NULL DEFAULT 90,
  difficulty text DEFAULT 'medium',
  topic text,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS stream text NOT NULL DEFAULT 'General';
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS question_image_url text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS options jsonb NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS option_a text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS option_b text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS option_c text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS option_d text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS correct_answer text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS correct_boolean boolean;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS blank_answer text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS accepted_answers jsonb NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS case_sensitive boolean NOT NULL DEFAULT false;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS matching_pairs jsonb NOT NULL DEFAULT '[]'::jsonb;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS explanation text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS hint text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS year text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS exam_category text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS time_limit_seconds integer NOT NULL DEFAULT 90;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS difficulty text DEFAULT 'medium';
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS topic text;
ALTER TABLE public.questions ADD COLUMN IF NOT EXISTS is_active boolean NOT NULL DEFAULT true;

CREATE INDEX IF NOT EXISTS idx_questions_unit_lookup
  ON public.questions (question_category, grade, subject, unit_number, question_number)
  WHERE is_active = true;

CREATE INDEX IF NOT EXISTS idx_questions_entrance_lookup
  ON public.questions (question_category, stream, subject, year)
  WHERE is_active = true;

COMMENT ON TABLE public.questions IS
  'Unified question bank for Unit Practice (MCQ, T/F, Blank, Matching), Unit Exam Mode, and Grade 12 National Entrance Exams (Natural & Social). Question images live in Hugging Face.';


-- ============================================================================
-- TABLE 5: `student_progress`
-- PURPOSE:
--   Stores synced quiz scores, practice accuracy, and Grade 12 exam attempts
--   per student, grade, and subject (flushed automatically when online).
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.student_progress (
  id text PRIMARY KEY,
  record_type text NOT NULL DEFAULT 'progress',
  student_phone text NOT NULL,
  student_name text NOT NULL DEFAULT 'Student',
  grade integer NOT NULL DEFAULT 9,
  subject text NOT NULL DEFAULT 'General',
  practice_questions_solved integer NOT NULL DEFAULT 0,
  practice_accuracy integer NOT NULL DEFAULT 0,
  exam_attempts integer NOT NULL DEFAULT 0,
  exam_average_score integer NOT NULL DEFAULT 0,
  report text,
  last_activity_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_student_progress_phone
  ON public.student_progress (student_phone, record_type);

COMMENT ON TABLE public.student_progress IS
  'Synced student practice & exam scores per grade and subject.';


-- ============================================================================
-- TABLE 6: `feedback_reports`
-- PURPOSE:
--   Stores student question error reports, tutor questions, and app feedback.
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.feedback_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  student_phone text,
  student_name text,
  grade integer,
  subject text,
  unit_number integer,
  question_id text,
  report_type text NOT NULL DEFAULT 'feedback',
  message text NOT NULL,
  status text NOT NULL DEFAULT 'open',
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_feedback_reports_created
  ON public.feedback_reports (created_at DESC);

COMMENT ON TABLE public.feedback_reports IS
  'In-app student feedback, tutor questions, and reported question issues.';


-- ============================================================================
-- RPC FUNCTIONS (SECURITY DEFINER — Zero-Cost Single-Query Auth & Package Flow)
-- ============================================================================

-- 1. Password Hasher (Matches Flutter SHA-256 + salt + pepper)
CREATE OR REPLACE FUNCTION public.hash_student_password(
  p_password text,
  p_salt text
)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = public, extensions
AS $$
  SELECT encode(
    digest(
      convert_to(p_password || '::' || p_salt || '::smart_learn_ethiopia_sec_2026', 'UTF8'),
      'sha256'
    ),
    'hex'
  );
$$;

-- 2. Check if phone number is already registered
CREATE OR REPLACE FUNCTION public.check_phone_registered(p_phone_number text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_exists boolean;
BEGIN
  SELECT EXISTS(
    SELECT 1 FROM public.students WHERE phone_number = trim(coalesce(p_phone_number, ''))
  ) INTO v_exists;
  RETURN jsonb_build_object('registered', v_exists);
END;
$$;

-- 3. Strict Student Registration (One phone = one account + instant device session)
CREATE OR REPLACE FUNCTION public.register_student_strict(
  p_phone_number text,
  p_full_name text,
  p_grade integer,
  p_stream text,
  p_password text,
  p_session_token text,
  p_device_id text,
  p_location text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_phone text := trim(coalesce(p_phone_number, ''));
  v_name text := trim(coalesce(p_full_name, ''));
  v_salt text;
  v_hash text;
  v_row public.students%ROWTYPE;
BEGIN
  IF length(v_phone) < 9 OR length(v_name) < 2 OR length(coalesce(p_password, '')) < 4 THEN
    RETURN jsonb_build_object(
      'success', false,
      'error_code', 'INVALID_INPUT',
      'message', 'Invalid name, phone number, or password.'
    );
  END IF;

  IF EXISTS (SELECT 1 FROM public.students WHERE phone_number = v_phone) THEN
    RETURN jsonb_build_object(
      'success', false,
      'error_code', 'ALREADY_REGISTERED',
      'message', 'This phone number is already registered.'
    );
  END IF;

  v_salt := encode(gen_random_bytes(16), 'hex');
  v_hash := public.hash_student_password(p_password, v_salt);

  INSERT INTO public.students (
    phone_number, full_name, grade, stream, location,
    password_salt, password_hash,
    active_session_token, active_device_id, last_login_at,
    is_active, unlocked_packages, package_expiries, pending_packages
  )
  VALUES (
    v_phone,
    v_name,
    coalesce(p_grade, 9),
    coalesce(nullif(trim(p_stream), ''), CASE WHEN coalesce(p_grade, 9) >= 11 THEN 'Natural' ELSE 'General' END),
    nullif(trim(coalesce(p_location, '')), ''),
    v_salt,
    v_hash,
    p_session_token,
    p_device_id,
    now(),
    true,
    '{}'::text[],
    '{}'::jsonb,
    '{}'::jsonb
  )
  RETURNING * INTO v_row;

  RETURN jsonb_build_object(
    'success', true,
    'id', v_row.id,
    'phone_number', v_row.phone_number,
    'full_name', v_row.full_name,
    'grade', v_row.grade,
    'stream', v_row.stream,
    'location', v_row.location,
    'is_admin', v_row.is_admin,
    'active_session_token', v_row.active_session_token,
    'unlocked_packages', v_row.unlocked_packages,
    'package_expiries', v_row.package_expiries,
    'pending_packages', v_row.pending_packages,
    'subscription_activated_at', v_row.subscription_activated_at,
    'subscription_expires_at', v_row.subscription_expires_at,
    'server_now', now()
  );
END;
$$;

-- 4. Strict Student Login (Blocks 2nd device until 1st device logs out or Support resets)
CREATE OR REPLACE FUNCTION public.login_student_strict(
  p_phone_number text,
  p_password text,
  p_new_session_token text,
  p_device_id text,
  p_current_session_token text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_phone text := trim(coalesce(p_phone_number, ''));
  v_row public.students%ROWTYPE;
  v_calc_hash text;
BEGIN
  SELECT * INTO v_row
  FROM public.students
  WHERE phone_number = v_phone
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'success', false,
      'error_code', 'ACCOUNT_NOT_FOUND',
      'message', 'No account found with this phone number.'
    );
  END IF;

  IF NOT v_row.is_active THEN
    RETURN jsonb_build_object(
      'success', false,
      'error_code', 'INACTIVE_ACCOUNT',
      'message', 'This account is suspended.'
    );
  END IF;

  v_calc_hash := public.hash_student_password(coalesce(p_password, ''), v_row.password_salt);
  IF v_calc_hash <> v_row.password_hash THEN
    RETURN jsonb_build_object(
      'success', false,
      'error_code', 'INVALID_PASSWORD',
      'message', 'Incorrect phone number or password.'
    );
  END IF;

  -- Strict Single-Device Lock
  IF v_row.active_session_token IS NOT NULL
     AND v_row.active_session_token <> ''
     AND v_row.active_device_id IS DISTINCT FROM p_device_id THEN
    RETURN jsonb_build_object(
      'success', false,
      'error_code', 'ACCOUNT_ACTIVE_ON_OTHER_DEVICE',
      'message', 'Account active on another device. Please log out from your previous device first.'
    );
  END IF;

  UPDATE public.students
  SET active_session_token = p_new_session_token,
      active_device_id = p_device_id,
      last_login_at = now(),
      updated_at = now()
  WHERE id = v_row.id
  RETURNING * INTO v_row;

  RETURN jsonb_build_object(
    'success', true,
    'id', v_row.id,
    'phone_number', v_row.phone_number,
    'full_name', v_row.full_name,
    'grade', v_row.grade,
    'stream', v_row.stream,
    'location', v_row.location,
    'is_admin', v_row.is_admin,
    'active_session_token', v_row.active_session_token,
    'unlocked_packages', v_row.unlocked_packages,
    'package_expiries', v_row.package_expiries,
    'pending_packages', v_row.pending_packages,
    'subscription_activated_at', v_row.subscription_activated_at,
    'subscription_expires_at', v_row.subscription_expires_at,
    'last_package_update', v_row.last_package_update,
    'server_now', now()
  );
END;
$$;

-- 5. Strict Logout (Clears active device lock)
CREATE OR REPLACE FUNCTION public.logout_student_strict(
  p_phone_number text,
  p_session_token text,
  p_device_id text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_phone text := trim(coalesce(p_phone_number, ''));
BEGIN
  UPDATE public.students
  SET active_session_token = NULL,
      active_device_id = NULL,
      updated_at = now()
  WHERE phone_number = v_phone
    AND (
      active_session_token = p_session_token
      OR active_device_id = p_device_id
    );

  RETURN jsonb_build_object('success', true);
END;
$$;

-- 6. Validate Session (Called ONLY on App Open/Resume & Before Play/Download — No Polling!)
CREATE OR REPLACE FUNCTION public.validate_student_session(
  p_phone_number text,
  p_session_token text,
  p_device_id text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_phone text := trim(coalesce(p_phone_number, ''));
  v_row public.students%ROWTYPE;
BEGIN
  SELECT * INTO v_row
  FROM public.students
  WHERE phone_number = v_phone;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('valid', false, 'status', 'not_authenticated');
  END IF;

  IF NOT v_row.is_active THEN
    RETURN jsonb_build_object('valid', false, 'status', 'account_suspended');
  END IF;

  IF v_row.active_session_token IS NULL
     OR v_row.active_session_token <> p_session_token
     OR v_row.active_device_id IS DISTINCT FROM p_device_id THEN
    RETURN jsonb_build_object('valid', false, 'status', 'session_revoked');
  END IF;

  RETURN jsonb_build_object(
    'valid', true,
    'status', 'valid',
    'id', v_row.id,
    'phone_number', v_row.phone_number,
    'full_name', v_row.full_name,
    'grade', v_row.grade,
    'stream', v_row.stream,
    'is_admin', v_row.is_admin,
    'unlocked_packages', v_row.unlocked_packages,
    'package_expiries', v_row.package_expiries,
    'pending_packages', v_row.pending_packages,
    'subscription_activated_at', v_row.subscription_activated_at,
    'subscription_expires_at', v_row.subscription_expires_at,
    'last_package_update', v_row.last_package_update,
    'server_now', now()
  );
END;
$$;

-- 7. Approve Payment Submission (Called by Cloudflare Worker / Service Role)
--    Grants package into `pending_packages` so countdown starts ONLY when student taps "Start Your Package"!
CREATE OR REPLACE FUNCTION public.approve_payment_submission(
  p_submission_id text,
  p_duration_minutes integer DEFAULT NULL,
  p_admin_notes text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_sub public.payment_submissions%ROWTYPE;
  v_mins integer;
  v_pkg text;
  v_entry jsonb;
BEGIN
  SELECT * INTO v_sub
  FROM public.payment_submissions
  WHERE id = p_submission_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'Submission not found');
  END IF;

  v_mins := coalesce(p_duration_minutes, v_sub.duration_minutes, 525600);
  IF v_mins <= 0 THEN v_mins := 525600; END IF;
  v_pkg := lower(trim(v_sub.package_type));

  UPDATE public.payment_submissions
  SET status = 'approved',
      duration_minutes = v_mins,
      verified_at = now(),
      admin_notes = coalesce(p_admin_notes, admin_notes, 'Approved via Telegram')
  WHERE id = p_submission_id;

  v_entry := jsonb_build_object(
    'package_id', v_pkg,
    'duration_minutes', v_mins,
    'approved_at', now(),
    'submission_id', p_submission_id
  );

  UPDATE public.students
  SET pending_packages = coalesce(pending_packages, '{}'::jsonb) || jsonb_build_object(v_pkg, v_entry),
      last_package_update = now(),
      updated_at = now()
  WHERE phone_number = trim(v_sub.user_phone);

  RETURN jsonb_build_object(
    'success', true,
    'user_phone', v_sub.user_phone,
    'package_id', v_pkg,
    'duration_minutes', v_mins
  );
END;
$$;

-- 8. Reject Payment Submission (Called by Cloudflare Worker / Service Role)
CREATE OR REPLACE FUNCTION public.reject_payment_submission(
  p_submission_id text,
  p_reason text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
BEGIN
  UPDATE public.payment_submissions
  SET status = 'rejected',
      verified_at = now(),
      admin_notes = coalesce(p_reason, 'Rejected by Admin')
  WHERE id = p_submission_id;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'message', 'Submission not found');
  END IF;

  RETURN jsonb_build_object('success', true);
END;
$$;

-- 9. Activate Ready Package ("Start Your Package" — Atomic 1-time activation)
CREATE OR REPLACE FUNCTION public.activate_ready_package(
  p_phone_number text,
  p_session_token text,
  p_device_id text,
  p_package_id text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_phone text := trim(coalesce(p_phone_number, ''));
  v_pkg text := lower(trim(coalesce(p_package_id, '')));
  v_row public.students%ROWTYPE;
  v_pending jsonb;
  v_mins integer;
  v_new_expiry timestamptz;
  v_new_unlocked text[];
BEGIN
  SELECT * INTO v_row
  FROM public.students
  WHERE phone_number = v_phone
  FOR UPDATE;

  IF NOT FOUND OR NOT v_row.is_active THEN
    RETURN jsonb_build_object('success', false, 'message', 'Account unavailable.');
  END IF;

  IF v_row.active_session_token IS NULL
     OR v_row.active_session_token <> p_session_token
     OR v_row.active_device_id IS DISTINCT FROM p_device_id THEN
    RETURN jsonb_build_object('success', false, 'message', 'Session revoked.');
  END IF;

  v_pending := v_row.pending_packages -> v_pkg;
  IF v_pending IS NULL THEN
    RETURN jsonb_build_object('success', false, 'message', 'Package not ready or already started.');
  END IF;

  v_mins := coalesce((v_pending ->> 'duration_minutes')::integer, 525600);
  IF v_mins <= 0 THEN v_mins := 525600; END IF;

  v_new_expiry := now() + (v_mins || ' minutes')::interval;

  SELECT array_agg(DISTINCT elem) INTO v_new_unlocked
  FROM unnest(coalesce(v_row.unlocked_packages, '{}'::text[]) || ARRAY[v_pkg]) AS elem;

  UPDATE public.students
  SET pending_packages = coalesce(pending_packages, '{}'::jsonb) - v_pkg,
      unlocked_packages = coalesce(v_new_unlocked, ARRAY[v_pkg]),
      package_expiries = coalesce(package_expiries, '{}'::jsonb) || jsonb_build_object(v_pkg, v_new_expiry),
      subscription_activated_at = coalesce(subscription_activated_at, now()),
      subscription_expires_at = GREATEST(coalesce(subscription_expires_at, v_new_expiry), v_new_expiry),
      last_package_update = now(),
      updated_at = now()
  WHERE id = v_row.id
  RETURNING * INTO v_row;

  RETURN jsonb_build_object(
    'success', true,
    'package_id', v_pkg,
    'expires_at', v_new_expiry,
    'unlocked_packages', v_row.unlocked_packages,
    'package_expiries', v_row.package_expiries,
    'pending_packages', v_row.pending_packages,
    'subscription_activated_at', v_row.subscription_activated_at,
    'subscription_expires_at', v_row.subscription_expires_at,
    'server_now', now()
  );
END;
$$;

-- 10. Fetch Student's Own Payment Submissions (Session-gated)
CREATE OR REPLACE FUNCTION public.get_student_submissions_strict(
  p_phone_number text,
  p_session_token text,
  p_device_id text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_phone text := trim(coalesce(p_phone_number, ''));
  v_valid boolean;
  v_list jsonb;
BEGIN
  SELECT EXISTS(
    SELECT 1 FROM public.students
    WHERE phone_number = v_phone
      AND is_active = true
      AND active_session_token = p_session_token
      AND active_device_id = p_device_id
  ) INTO v_valid;

  IF NOT v_valid THEN
    RETURN jsonb_build_object('success', false, 'submissions', '[]'::jsonb);
  END IF;

  SELECT coalesce(jsonb_agg(row_to_json(s) ORDER BY s.submitted_at DESC), '[]'::jsonb)
  INTO v_list
  FROM (
    SELECT id, user_phone, student_name, grade, package_type, duration_minutes,
           payment_method, transaction_ref, amount_paid, status,
           submitted_at, verified_at, admin_notes
    FROM public.payment_submissions
    WHERE user_phone = v_phone
    ORDER BY submitted_at DESC
    LIMIT 30
  ) s;

  RETURN jsonb_build_object('success', true, 'submissions', v_list);
END;
$$;


-- ============================================================================
-- ROW LEVEL SECURITY (RLS) & FUNCTION GRANTS
-- ============================================================================
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.learning_contents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.feedback_reports ENABLE ROW LEVEL SECURITY;

-- Clean existing policies before re-creating
DROP POLICY IF EXISTS "service_role_full_students" ON public.students;
DROP POLICY IF EXISTS "service_role_full_payments" ON public.payment_submissions;
DROP POLICY IF EXISTS "public_read_active_learning_contents" ON public.learning_contents;
DROP POLICY IF EXISTS "service_role_full_learning_contents" ON public.learning_contents;
DROP POLICY IF EXISTS "public_read_active_questions" ON public.questions;
DROP POLICY IF EXISTS "service_role_full_questions" ON public.questions;
DROP POLICY IF EXISTS "anon_rw_student_progress" ON public.student_progress;
DROP POLICY IF EXISTS "anon_insert_feedback_reports" ON public.feedback_reports;
DROP POLICY IF EXISTS "service_role_full_feedback" ON public.feedback_reports;

-- `students` & `payment_submissions`: locked to service_role; clients use RPCs only
CREATE POLICY "service_role_full_students"
  ON public.students FOR ALL TO service_role USING (true) WITH CHECK (true);

CREATE POLICY "service_role_full_payments"
  ON public.payment_submissions FOR ALL TO service_role USING (true) WITH CHECK (true);

-- `learning_contents`: students can read active rows; only service_role can write
CREATE POLICY "public_read_active_learning_contents"
  ON public.learning_contents FOR SELECT TO anon, authenticated
  USING (is_active = true);

CREATE POLICY "service_role_full_learning_contents"
  ON public.learning_contents FOR ALL TO service_role USING (true) WITH CHECK (true);

-- `questions`: students can read active rows; only service_role can write
CREATE POLICY "public_read_active_questions"
  ON public.questions FOR SELECT TO anon, authenticated
  USING (is_active = true);

CREATE POLICY "service_role_full_questions"
  ON public.questions FOR ALL TO service_role USING (true) WITH CHECK (true);

-- `student_progress`: students sync progress
CREATE POLICY "anon_rw_student_progress"
  ON public.student_progress FOR ALL TO anon, authenticated
  USING (true) WITH CHECK (true);

-- `feedback_reports`: students can submit feedback/reports
CREATE POLICY "anon_insert_feedback_reports"
  ON public.feedback_reports FOR INSERT TO anon, authenticated
  WITH CHECK (true);

CREATE POLICY "service_role_full_feedback"
  ON public.feedback_reports FOR ALL TO service_role USING (true) WITH CHECK (true);

-- RPC Permissions
REVOKE ALL ON FUNCTION public.approve_payment_submission(text, integer, text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.reject_payment_submission(text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.approve_payment_submission(text, integer, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.reject_payment_submission(text, text) TO service_role;

GRANT EXECUTE ON FUNCTION public.check_phone_registered(text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.register_student_strict(text, text, integer, text, text, text, text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.login_student_strict(text, text, text, text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.logout_student_strict(text, text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.validate_student_session(text, text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.activate_ready_package(text, text, text, text) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_student_submissions_strict(text, text, text) TO anon, authenticated;