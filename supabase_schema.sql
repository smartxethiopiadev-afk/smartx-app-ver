-- ==============================================================================
-- STREAMLINED PRODUCTION SUPABASE / POSTGRESQL DATABASE SCHEMA
-- 6 CORE TABLES ONLY · ZERO SAMPLE / SEED DATA
--
-- Core Tables:
--   1. public.students
--   2. public.videos
--   3. public.short_notes
--   4. public.questions
--   5. public.student_learning_progress
--   6. public.feedback_reports
--
-- Storage Buckets (3): videos, thumbnails, payment_receipts
-- ==============================================================================

-- 1. DROP UNUSED / LEGACY VIEWS & TABLES
DROP VIEW IF EXISTS public.quizzes CASCADE;
DROP TABLE IF EXISTS
    public.worksheets,
    public.activation_codes,
    public.packages,
    public.subscriptions,
    public.practice_questions,
    public.app_tutorials,
    public.video_favorites,
    public.download_analytics,
    public.payment_submissions,
    public.price_plans,
    public.question_reports,
    public.exam_questions,
    public.app_announcements
CASCADE;

-- EXTENSIONS
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Helper: Immutable Ethiopian Phone Normalizer (09... / +2519... -> 09...)
CREATE OR REPLACE FUNCTION public.normalize_ethiopian_phone(p_phone TEXT)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    v_digits TEXT;
BEGIN
    v_digits := regexp_replace(COALESCE(p_phone, ''), '\D', '', 'g');
    IF v_digits LIKE '251%' AND length(v_digits) = 12 THEN
        RETURN '0' || substr(v_digits, 4);
    ELSIF length(v_digits) = 9 AND (v_digits LIKE '9%' OR v_digits LIKE '7%') THEN
        RETURN '0' || v_digits;
    END IF;
    RETURN v_digits;
END;
$$;

-- ==============================================================================
-- 1. TABLE: students
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.students (
    phone_number TEXT PRIMARY KEY,
    full_name TEXT NOT NULL,
    grade INTEGER NOT NULL DEFAULT 9 CHECK (grade IN (9, 10, 11, 12)),
    stream TEXT DEFAULT 'General' CHECK (stream IN ('Natural', 'Social', 'General')),
    password_hash TEXT,
    password_salt TEXT,
    session_token TEXT,
    active_session_token TEXT,
    device_id TEXT,

    -- Subscription & Expiration
    subscription_status TEXT NOT NULL DEFAULT 'free' CHECK (subscription_status IN ('free', 'active', 'expired', 'trial')),
    subscription_activated_at TIMESTAMPTZ,
    subscription_expires_at TIMESTAMPTZ,
    subscription_duration_days INTEGER DEFAULT 365,
    activation_code TEXT,
    unlocked_packages TEXT[] NOT NULL DEFAULT '{}',
    last_package_update TIMESTAMPTZ,

    -- Home progressive tracking Like counter
    liked_app BOOLEAN NOT NULL DEFAULT false,
    likes_count INTEGER NOT NULL DEFAULT 0,
    last_liked_at TIMESTAMPTZ,

    is_active BOOLEAN NOT NULL DEFAULT true,
    is_admin BOOLEAN NOT NULL DEFAULT false,
    last_login_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    last_active_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    CONSTRAINT uq_students_phone_number UNIQUE (phone_number)
);

ALTER TABLE public.students
    ADD COLUMN IF NOT EXISTS active_session_token TEXT,
    ADD COLUMN IF NOT EXISTS device_id TEXT,
    ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS liked_app BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS likes_count INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS last_liked_at TIMESTAMPTZ;

DO $$
BEGIN
    ALTER TABLE public.students
        ADD CONSTRAINT uq_students_phone_number UNIQUE (phone_number);
EXCEPTION
    WHEN duplicate_table THEN NULL;
    WHEN duplicate_object THEN NULL;
END $$;

UPDATE public.students
SET active_session_token = session_token
WHERE active_session_token IS NULL AND session_token IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_students_phone ON public.students (phone_number);
CREATE UNIQUE INDEX IF NOT EXISTS idx_students_normalized_phone_unique
    ON public.students (public.normalize_ethiopian_phone(phone_number));
CREATE INDEX IF NOT EXISTS idx_students_session_token ON public.students (session_token);
CREATE INDEX IF NOT EXISTS idx_students_active_session ON public.students (phone_number, active_session_token, device_id);
CREATE INDEX IF NOT EXISTS idx_students_grade ON public.students (grade);
CREATE INDEX IF NOT EXISTS idx_students_sub_status ON public.students (subscription_status);
CREATE INDEX IF NOT EXISTS idx_students_expires ON public.students (subscription_expires_at);

-- ==============================================================================
-- 2. TABLE: videos (Curriculum, Tutorials, Announcements, Price Plans & Config)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.videos (
    id TEXT PRIMARY KEY,
    grade INTEGER NOT NULL DEFAULT 0 CHECK (grade IN (0, 9, 10, 11, 12)),
    subject TEXT NOT NULL DEFAULT '',
    unit_number INTEGER NOT NULL DEFAULT 1,
    part_number INTEGER NOT NULL DEFAULT 1,
    title TEXT NOT NULL,
    description TEXT,
    video_type TEXT NOT NULL DEFAULT 'curriculum'
        CHECK (video_type IN ('curriculum', 'how_to_start', 'motivation', 'price_plan', 'announcement', 'app_config')),
    cover_image_url TEXT,
    video_url TEXT DEFAULT '',
    play_link TEXT,
    download_url TEXT,
    youtube_video_id TEXT,
    storage_path TEXT,
    thumbnail_url TEXT,
    price_plan_html TEXT,
    html_content TEXT,
    bank_account_info TEXT,
    telegram_admin_url TEXT DEFAULT '',
    price_etb NUMERIC(10, 2) DEFAULT 0.0,
    link_url TEXT,
    link_label TEXT,
    target_grade INTEGER,
    category TEXT,
    duration_text TEXT NOT NULL DEFAULT '15 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_downloadable BOOLEAN NOT NULL DEFAULT true,
    is_free BOOLEAN NOT NULL DEFAULT false,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.videos DROP CONSTRAINT IF EXISTS videos_grade_check;
ALTER TABLE public.videos
    ADD CONSTRAINT videos_grade_check CHECK (grade IN (0, 9, 10, 11, 12));

ALTER TABLE public.videos
    ADD COLUMN IF NOT EXISTS video_type TEXT NOT NULL DEFAULT 'curriculum',
    ADD COLUMN IF NOT EXISTS download_url TEXT,
    ADD COLUMN IF NOT EXISTS youtube_video_id TEXT,
    ADD COLUMN IF NOT EXISTS play_link TEXT,
    ADD COLUMN IF NOT EXISTS price_plan_html TEXT,
    ADD COLUMN IF NOT EXISTS html_content TEXT,
    ADD COLUMN IF NOT EXISTS bank_account_info TEXT,
    ADD COLUMN IF NOT EXISTS telegram_admin_url TEXT DEFAULT '',
    ADD COLUMN IF NOT EXISTS price_etb NUMERIC(10, 2) DEFAULT 0.0,
    ADD COLUMN IF NOT EXISTS link_url TEXT,
    ADD COLUMN IF NOT EXISTS link_label TEXT,
    ADD COLUMN IF NOT EXISTS target_grade INTEGER,
    ADD COLUMN IF NOT EXISTS category TEXT,
    ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT true;

ALTER TABLE public.videos DROP CONSTRAINT IF EXISTS videos_video_type_check;
ALTER TABLE public.videos
    ADD CONSTRAINT videos_video_type_check
    CHECK (video_type IN ('curriculum', 'how_to_start', 'motivation', 'price_plan', 'announcement', 'app_config'));

ALTER TABLE public.videos ALTER COLUMN video_url DROP NOT NULL;

CREATE INDEX IF NOT EXISTS idx_videos_lookup ON public.videos (grade, subject, unit_number, part_number);
CREATE INDEX IF NOT EXISTS idx_videos_order ON public.videos (grade, subject, order_index);
CREATE INDEX IF NOT EXISTS idx_videos_type ON public.videos (video_type, is_active, order_index);

-- ==============================================================================
-- 3. TABLE: short_notes
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.short_notes (
    id TEXT PRIMARY KEY,
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
    title TEXT NOT NULL,
    pdf_url TEXT NOT NULL,
    storage_path TEXT,
    page_count INTEGER DEFAULT 1,
    file_size_mb NUMERIC(5, 2) DEFAULT 1.5,
    summary TEXT,
    is_free BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_short_notes_lookup ON public.short_notes (grade, subject, unit_number);

-- ==============================================================================
-- 4. TABLE: questions (Practice, Subject Exam, and Grade 12 Entrance Exam)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.questions (
    id TEXT PRIMARY KEY,
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    stream TEXT DEFAULT 'General',
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
    question_number INTEGER NOT NULL DEFAULT 1,
    order_index INTEGER NOT NULL DEFAULT 1,
    question_type TEXT NOT NULL DEFAULT 'multipleChoice'
        CHECK (question_type IN ('multipleChoice', 'multiple_choice', 'trueFalse', 'true_false', 'blankSpace', 'blank_space', 'matching')),
    question_text TEXT NOT NULL,
    question_html TEXT,
    question_image_url TEXT,
    options JSONB NOT NULL DEFAULT '[]'::jsonb,
    matching_pairs JSONB,
    correct_answer TEXT,
    explanation TEXT,
    explanation_html TEXT,
    year TEXT,
    exam_category TEXT NOT NULL DEFAULT 'practice'
        CHECK (exam_category IN ('practice', 'exam', 'entrance_12')),
    topic TEXT,
    difficulty TEXT DEFAULT 'medium',
    time_limit_seconds INTEGER DEFAULT 60,
    is_free BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.questions
    ADD COLUMN IF NOT EXISTS stream TEXT DEFAULT 'General',
    ADD COLUMN IF NOT EXISTS order_index INTEGER NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS question_image_url TEXT,
    ADD COLUMN IF NOT EXISTS year TEXT,
    ADD COLUMN IF NOT EXISTS exam_category TEXT NOT NULL DEFAULT 'practice',
    ADD COLUMN IF NOT EXISTS topic TEXT,
    ADD COLUMN IF NOT EXISTS time_limit_seconds INTEGER DEFAULT 60;

CREATE INDEX IF NOT EXISTS idx_questions_lookup ON public.questions (grade, subject, exam_category, unit_number, question_number);
CREATE INDEX IF NOT EXISTS idx_questions_entrance ON public.questions (grade, stream, subject, exam_category, order_index);

-- ==============================================================================
-- 5. TABLE: student_learning_progress (Mastery, Leaderboard, Likes & Downloads)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.student_learning_progress (
    id TEXT PRIMARY KEY,
    student_phone TEXT NOT NULL,
    student_name TEXT DEFAULT 'Student',
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,
    total_units INTEGER DEFAULT 6,
    notes_downloaded INTEGER DEFAULT 0,
    practice_questions_solved INTEGER DEFAULT 0,
    practice_accuracy INTEGER DEFAULT 0,
    exam_attempts INTEGER DEFAULT 0,
    exam_average_score INTEGER DEFAULT 0,
    exam_12_score INTEGER DEFAULT 0,
    exam_12_time_seconds INTEGER DEFAULT 0,
    exam_12_correct_count INTEGER DEFAULT 0,
    exam_12_total_questions INTEGER DEFAULT 0,
    exam_12_stream TEXT DEFAULT 'Natural',
    exam_12_updated_at TIMESTAMPTZ,
    videos_watched INTEGER DEFAULT 0,
    videos_downloaded INTEGER DEFAULT 0,
    download_count INTEGER NOT NULL DEFAULT 0,
    downloaded_items JSONB NOT NULL DEFAULT '[]'::jsonb,
    study_streak_days INTEGER DEFAULT 1,
    composite_mastery INTEGER DEFAULT 0,
    mastery_level TEXT DEFAULT 'needs_work',
    is_liked BOOLEAN NOT NULL DEFAULT false,
    liked_at TIMESTAMPTZ,
    report TEXT DEFAULT '',
    last_activity_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.student_learning_progress
    ADD COLUMN IF NOT EXISTS exam_12_score INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS exam_12_time_seconds INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS exam_12_correct_count INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS exam_12_total_questions INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS exam_12_stream TEXT DEFAULT 'Natural',
    ADD COLUMN IF NOT EXISTS exam_12_updated_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS download_count INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS downloaded_items JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS is_liked BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS liked_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS report TEXT DEFAULT '';

CREATE INDEX IF NOT EXISTS idx_progress_student ON public.student_learning_progress (student_phone);
CREATE INDEX IF NOT EXISTS idx_progress_grade ON public.student_learning_progress (grade);
CREATE INDEX IF NOT EXISTS idx_progress_subject ON public.student_learning_progress (subject);
CREATE INDEX IF NOT EXISTS idx_progress_mastery ON public.student_learning_progress (composite_mastery);
CREATE INDEX IF NOT EXISTS idx_progress_exam_12_leaderboard ON public.student_learning_progress (grade, subject, exam_12_score DESC, exam_12_time_seconds ASC);
CREATE INDEX IF NOT EXISTS idx_progress_exam_12_all ON public.student_learning_progress (grade, exam_12_score DESC, exam_12_time_seconds ASC);

-- ==============================================================================
-- 6. TABLE: feedback_reports (Feedback, Issue Reports, Question Reports & Receipts)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.feedback_reports (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL DEFAULT 'report'
        CHECK (type IN ('feedback', 'report', 'question_report', 'payment_receipt')),
    category TEXT NOT NULL DEFAULT 'General',
    rating INTEGER DEFAULT 5,
    grade TEXT DEFAULT 'All Grades',
    grade_int INTEGER DEFAULT 9,
    subject TEXT DEFAULT 'General',
    unit_number INTEGER DEFAULT 1,
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    author_name TEXT DEFAULT 'Student',
    author_phone TEXT DEFAULT '',
    urgency TEXT DEFAULT 'normal' CHECK (urgency IN ('minor', 'normal', 'high', 'critical')),
    status TEXT DEFAULT 'under_review'
        CHECK (status IN ('received', 'under_review', 'investigating', 'resolved', 'closed', 'pending', 'approved', 'rejected', 'reviewed', 'dismissed')),
    admin_notes TEXT DEFAULT '',
    resolved_at TIMESTAMPTZ,

    -- Question error report fields
    question_id TEXT,
    question_number INTEGER DEFAULT 1,
    stream TEXT,
    question_excerpt TEXT,
    report_reason TEXT,

    -- Payment receipt verification fields
    user_phone TEXT,
    student_name TEXT,
    package_type TEXT DEFAULT 'all_subjects',
    payment_method TEXT CHECK (payment_method IS NULL OR payment_method IN ('telebirr', 'cbe', 'bank_transfer')),
    transaction_ref TEXT,
    receipt_image_url TEXT,
    amount_paid NUMERIC(10, 2) DEFAULT 0.0,
    submitted_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    verified_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.feedback_reports DROP CONSTRAINT IF EXISTS feedback_reports_type_check;
ALTER TABLE public.feedback_reports DROP CONSTRAINT IF EXISTS feedback_reports_status_check;

ALTER TABLE public.feedback_reports
    ADD COLUMN IF NOT EXISTS grade_int INTEGER DEFAULT 9,
    ADD COLUMN IF NOT EXISTS question_id TEXT,
    ADD COLUMN IF NOT EXISTS question_number INTEGER DEFAULT 1,
    ADD COLUMN IF NOT EXISTS stream TEXT,
    ADD COLUMN IF NOT EXISTS question_excerpt TEXT,
    ADD COLUMN IF NOT EXISTS report_reason TEXT,
    ADD COLUMN IF NOT EXISTS user_phone TEXT,
    ADD COLUMN IF NOT EXISTS student_name TEXT,
    ADD COLUMN IF NOT EXISTS package_type TEXT DEFAULT 'all_subjects',
    ADD COLUMN IF NOT EXISTS payment_method TEXT,
    ADD COLUMN IF NOT EXISTS transaction_ref TEXT,
    ADD COLUMN IF NOT EXISTS receipt_image_url TEXT,
    ADD COLUMN IF NOT EXISTS amount_paid NUMERIC(10, 2) DEFAULT 0.0,
    ADD COLUMN IF NOT EXISTS submitted_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    ADD COLUMN IF NOT EXISTS verified_at TIMESTAMPTZ;

ALTER TABLE public.feedback_reports
    ADD CONSTRAINT feedback_reports_type_check
    CHECK (type IN ('feedback', 'report', 'question_report', 'payment_receipt'));

ALTER TABLE public.feedback_reports
    ADD CONSTRAINT feedback_reports_status_check
    CHECK (status IN ('received', 'under_review', 'investigating', 'resolved', 'closed', 'pending', 'approved', 'rejected', 'reviewed', 'dismissed'));

CREATE INDEX IF NOT EXISTS idx_feedback_type ON public.feedback_reports (type);
CREATE INDEX IF NOT EXISTS idx_feedback_status ON public.feedback_reports (status);
CREATE INDEX IF NOT EXISTS idx_feedback_subject ON public.feedback_reports (subject);
CREATE INDEX IF NOT EXISTS idx_feedback_grade ON public.feedback_reports (grade);
CREATE INDEX IF NOT EXISTS idx_feedback_phone ON public.feedback_reports (author_phone);
CREATE INDEX IF NOT EXISTS idx_feedback_payment_phone ON public.feedback_reports (user_phone, type);
CREATE INDEX IF NOT EXISTS idx_feedback_tx_ref ON public.feedback_reports (transaction_ref);

-- ==============================================================================
-- PACKAGE NORMALIZATION & ACTIVATION RPCs
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.normalize_package_id(
    p_package_id TEXT,
    p_grade INTEGER DEFAULT 9
)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    v_pkg TEXT := lower(trim(COALESCE(p_package_id, '')));
    v_grade INTEGER := CASE WHEN p_grade IN (9, 10, 11, 12) THEN p_grade ELSE 9 END;
    v_match TEXT[];
BEGIN
    IF v_pkg = '' THEN
        RETURN 'pkg_grade_' || v_grade;
    END IF;

    IF v_pkg IN ('pkg_all_grades', 'all_grades', 'all_inclusive', 'pkg_all_inclusive', 'all')
       OR v_pkg LIKE '%vip%'
       OR v_pkg LIKE '%all_grades%'
       OR v_pkg LIKE '%all grades%'
       OR v_pkg LIKE '%9-12%' THEN
        RETURN 'pkg_all_grades';
    END IF;

    IF v_pkg LIKE '%exam%'
       OR v_pkg LIKE '%entrance%'
       OR v_pkg LIKE '%matric%'
       OR v_pkg IN ('pkg_social_12', 'pkg_natural_12') THEN
        IF v_pkg LIKE '%social%' THEN
            RETURN 'pkg_exam_12_social';
        ELSIF v_pkg LIKE '%natural%' THEN
            RETURN 'pkg_exam_12_natural';
        ELSE
            RETURN 'pkg_exam_12';
        END IF;
    END IF;

    v_match := regexp_match(v_pkg, '^(?:pkg_)?(?:grade_|g)?(9|10|11|12)[_\s-]+([a-z][a-z0-9_]+)$');
    IF v_match IS NOT NULL AND v_match[2] NOT IN ('exam', 'mode', 'video', 'pdf', 'notes') THEN
        RETURN 'pkg_g' || v_match[1] || '_' || v_match[2];
    END IF;

    v_match := regexp_match(v_pkg, '^(?:pkg_)?(?:grade|g)[_\s-]?(9|10|11|12)$');
    IF v_match IS NOT NULL THEN
        RETURN 'pkg_grade_' || v_match[1];
    END IF;

    IF v_pkg IN ('all_subjects', 'all subjects', 'receipt submission') OR v_pkg LIKE '%full grade%' THEN
        RETURN 'pkg_grade_' || v_grade;
    END IF;

    RETURN v_pkg;
END;
$$;

GRANT EXECUTE ON FUNCTION public.normalize_package_id(TEXT, INTEGER) TO anon, authenticated;

CREATE OR REPLACE FUNCTION public.activate_student_package(
    p_phone_number TEXT,
    p_package_id TEXT,
    p_code TEXT DEFAULT NULL,
    p_duration_days INTEGER DEFAULT 365,
    p_duration_minutes INTEGER DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_clean_phone TEXT;
    v_canonical_pkg TEXT;
    v_student_rec RECORD;
    v_activated_at TIMESTAMPTZ;
    v_new_expires_at TIMESTAMPTZ;
    v_expires_at TIMESTAMPTZ;
    v_packages TEXT[];
BEGIN
    v_clean_phone := trim(p_phone_number);
    v_activated_at := timezone('utc'::text, now());

    SELECT * INTO v_student_rec
    FROM public.students
    WHERE public.normalize_ethiopian_phone(phone_number) = public.normalize_ethiopian_phone(v_clean_phone)
       OR phone_number = v_clean_phone
    LIMIT 1;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'ተማሪው በመረጃ ቋቱ ውስጥ አልተገኘም።');
    END IF;

    v_canonical_pkg := public.normalize_package_id(p_package_id, v_student_rec.grade);

    IF p_duration_minutes IS NOT NULL AND p_duration_minutes > 0 THEN
        v_new_expires_at := v_activated_at + (p_duration_minutes || ' minutes')::INTERVAL;
    ELSE
        v_new_expires_at := v_activated_at + (COALESCE(p_duration_days, 365) || ' days')::INTERVAL;
    END IF;

    IF v_student_rec.subscription_expires_at IS NOT NULL AND v_student_rec.subscription_expires_at > v_new_expires_at THEN
        v_expires_at := v_student_rec.subscription_expires_at;
    ELSE
        v_expires_at := v_new_expires_at;
    END IF;

    v_packages := COALESCE(v_student_rec.unlocked_packages, '{}'::TEXT[]);
    IF v_canonical_pkg IS NOT NULL AND trim(v_canonical_pkg) <> '' AND NOT (v_canonical_pkg = ANY(v_packages)) THEN
        v_packages := array_append(v_packages, v_canonical_pkg);
    END IF;

    UPDATE public.students
    SET
        unlocked_packages = v_packages,
        subscription_status = 'active',
        subscription_activated_at = COALESCE(v_student_rec.subscription_activated_at, v_activated_at),
        subscription_expires_at = v_expires_at,
        subscription_duration_days = GREATEST(COALESCE(v_student_rec.subscription_duration_days, 0), COALESCE(p_duration_days, 365)),
        activation_code = COALESCE(p_code, v_student_rec.activation_code),
        last_package_update = v_activated_at,
        updated_at = v_activated_at
    WHERE phone_number = v_student_rec.phone_number;

    RETURN jsonb_build_object(
        'success', true,
        'message', 'ጥቅሉ በተሳካ ሁኔታ ተከፍቷል!',
        'package_id', v_canonical_pkg,
        'unlocked_packages', v_packages,
        'activated_at', COALESCE(v_student_rec.subscription_activated_at, v_activated_at),
        'expires_at', v_expires_at
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.redeem_activation_code(
    p_phone TEXT,
    p_code TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_pkg TEXT;
    v_lower TEXT := lower(trim(COALESCE(p_code, '')));
BEGIN
    IF v_lower LIKE '%all%' OR v_lower LIKE '%vip%' THEN
        v_pkg := 'pkg_all_grades';
    ELSIF v_lower LIKE '%exam%' AND v_lower LIKE '%social%' THEN
        v_pkg := 'pkg_exam_12_social';
    ELSIF v_lower LIKE '%exam%' AND v_lower LIKE '%natural%' THEN
        v_pkg := 'pkg_exam_12_natural';
    ELSIF v_lower LIKE '%exam%' OR v_lower LIKE '%entrance%' THEN
        v_pkg := 'pkg_exam_12';
    ELSIF v_lower LIKE '%grade_9%' OR v_lower LIKE '%g9%' THEN
        v_pkg := 'pkg_grade_9';
    ELSIF v_lower LIKE '%grade_10%' OR v_lower LIKE '%g10%' THEN
        v_pkg := 'pkg_grade_10';
    ELSIF v_lower LIKE '%grade_11%' OR v_lower LIKE '%g11%' THEN
        v_pkg := 'pkg_grade_11';
    ELSIF v_lower LIKE '%grade_12%' OR v_lower LIKE '%g12%' THEN
        v_pkg := 'pkg_grade_12';
    ELSE
        v_pkg := 'pkg_all_grades';
    END IF;

    RETURN public.activate_student_package(
        p_phone_number := p_phone,
        p_package_id := v_pkg,
        p_code := p_code,
        p_duration_days := 365
    );
END;
$$;

-- ==============================================================================
-- AUTHENTICATION, STRICT SINGLE-DEVICE LOCK & HOME LIKE RPCs
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.hash_student_password(
    p_password TEXT,
    p_salt TEXT
)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
SET search_path = public, extensions
AS $$
    SELECT encode(
        digest(convert_to(p_password || '::' || p_salt || '::smart_learn_ethiopia_sec_2026', 'UTF8'), 'sha256'),
        'hex'
    );
$$;

CREATE OR REPLACE FUNCTION public.check_phone_registered(p_phone_number TEXT)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_norm_phone TEXT;
    v_exists BOOLEAN;
BEGIN
    v_norm_phone := public.normalize_ethiopian_phone(p_phone_number);
    IF v_norm_phone IS NULL OR length(v_norm_phone) < 9 THEN
        RETURN jsonb_build_object('registered', false);
    END IF;

    SELECT EXISTS (
        SELECT 1 FROM public.students
        WHERE public.normalize_ethiopian_phone(phone_number) = v_norm_phone
    ) INTO v_exists;

    RETURN jsonb_build_object('registered', COALESCE(v_exists, false));
END;
$$;

CREATE OR REPLACE FUNCTION public.register_student_strict(
    p_phone_number TEXT,
    p_full_name TEXT,
    p_grade INTEGER,
    p_stream TEXT,
    p_password TEXT,
    p_session_token TEXT,
    p_device_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_norm_phone TEXT;
    v_clean_name TEXT;
    v_clean_pass TEXT;
    v_clean_token TEXT;
    v_clean_device TEXT;
    v_stream TEXT;
    v_grade INTEGER;
    v_salt TEXT;
    v_hash TEXT;
    v_now TIMESTAMPTZ := timezone('utc'::text, now());
BEGIN
    v_norm_phone := public.normalize_ethiopian_phone(p_phone_number);
    v_clean_name := trim(COALESCE(p_full_name, ''));
    v_clean_pass := trim(COALESCE(p_password, ''));
    v_clean_token := trim(COALESCE(p_session_token, ''));
    v_clean_device := trim(COALESCE(p_device_id, ''));
    v_grade := CASE WHEN p_grade IN (9, 10, 11, 12) THEN p_grade ELSE 12 END;
    v_stream := CASE
        WHEN v_grade >= 11 AND p_stream IN ('Natural', 'Social') THEN p_stream
        WHEN v_grade >= 11 THEN 'Natural'
        ELSE 'General'
    END;

    IF v_norm_phone IS NULL OR length(v_norm_phone) < 9 THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_INPUT', 'message', 'Please enter a valid Ethiopian phone number.');
    END IF;

    IF length(v_clean_name) < 2 THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_INPUT', 'message', 'Please enter your full name.');
    END IF;

    IF length(v_clean_pass) < 4 THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_INPUT', 'message', 'Password must be at least 4 characters.');
    END IF;

    IF v_clean_token = '' OR v_clean_device = '' THEN
        RETURN jsonb_build_object('success', false, 'error_code', 'INVALID_INPUT', 'message', 'Device session identifier is required.');
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.students
        WHERE public.normalize_ethiopian_phone(phone_number) = v_norm_phone
    ) THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'ALREADY_REGISTERED',
            'message', 'This phone number is already registered. Please log in instead.'
        );
    END IF;

    v_salt := encode(gen_random_bytes(16), 'hex');
    v_hash := public.hash_student_password(v_clean_pass, v_salt);

    BEGIN
        INSERT INTO public.students (
            phone_number,
            full_name,
            grade,
            stream,
            password_hash,
            password_salt,
            session_token,
            active_session_token,
            device_id,
            subscription_status,
            unlocked_packages,
            is_active,
            last_login_at,
            last_active_at,
            created_at,
            updated_at
        ) VALUES (
            v_norm_phone,
            v_clean_name,
            v_grade,
            v_stream,
            v_hash,
            v_salt,
            v_clean_token,
            v_clean_token,
            v_clean_device,
            'free',
            '{}'::TEXT[],
            true,
            v_now,
            v_now,
            v_now,
            v_now
        );
    EXCEPTION
        WHEN unique_violation THEN
            RETURN jsonb_build_object(
                'success', false,
                'error_code', 'ALREADY_REGISTERED',
                'message', 'This phone number is already registered. Please log in instead.'
            );
    END;

    RETURN jsonb_build_object(
        'success', true,
        'phone_number', v_norm_phone,
        'full_name', v_clean_name,
        'grade', v_grade,
        'stream', v_stream,
        'active_session_token', v_clean_token,
        'device_id', v_clean_device,
        'unlocked_packages', '[]'::jsonb,
        'subscription_status', 'free'
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.login_student_strict(
    p_phone_number TEXT,
    p_password TEXT,
    p_new_session_token TEXT,
    p_device_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_norm_phone TEXT;
    v_clean_pass TEXT;
    v_clean_token TEXT;
    v_clean_device TEXT;
    v_rec public.students%ROWTYPE;
    v_expected_hash TEXT;
    v_existing_token TEXT;
    v_new_salt TEXT;
    v_now TIMESTAMPTZ := timezone('utc'::text, now());
BEGIN
    v_norm_phone := public.normalize_ethiopian_phone(p_phone_number);
    v_clean_pass := trim(COALESCE(p_password, ''));
    v_clean_token := trim(COALESCE(p_new_session_token, ''));
    v_clean_device := trim(COALESCE(p_device_id, ''));

    IF v_norm_phone IS NULL OR length(v_norm_phone) < 9 OR v_clean_pass = '' OR v_clean_token = '' OR v_clean_device = '' THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'INVALID_CREDENTIALS',
            'message', 'Phone number, password, and device identifier are required.'
        );
    END IF;

    SELECT * INTO v_rec
    FROM public.students
    WHERE public.normalize_ethiopian_phone(phone_number) = v_norm_phone
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'ACCOUNT_NOT_FOUND',
            'message', 'Account not found. Please register first.'
        );
    END IF;

    IF COALESCE(v_rec.is_active, true) = false THEN
        RETURN jsonb_build_object(
            'success', false,
            'error_code', 'INACTIVE_ACCOUNT',
            'message', 'This account is currently suspended. Please contact support.'
        );
    END IF;

    IF v_rec.password_hash IS NOT NULL AND v_rec.password_hash <> '' AND v_rec.password_salt IS NOT NULL AND v_rec.password_salt <> '' THEN
        v_expected_hash := public.hash_student_password(v_clean_pass, v_rec.password_salt);
        IF v_expected_hash <> v_rec.password_hash THEN
            RETURN jsonb_build_object(
                'success', false,
                'error_code', 'INVALID_PASSWORD',
                'message', 'Incorrect password. Please try again.'
            );
        END IF;
    ELSE
        v_new_salt := encode(gen_random_bytes(16), 'hex');
        UPDATE public.students
        SET password_salt = v_new_salt,
            password_hash = public.hash_student_password(v_clean_pass, v_new_salt)
        WHERE phone_number = v_rec.phone_number;
    END IF;

    v_existing_token := NULLIF(COALESCE(v_rec.active_session_token, v_rec.session_token, ''), '');
    IF v_existing_token IS NOT NULL THEN
        IF v_rec.device_id IS NULL OR trim(v_rec.device_id) = '' OR v_rec.device_id <> v_clean_device THEN
            RETURN jsonb_build_object(
                'success', false,
                'error_code', 'ACCOUNT_ACTIVE_ON_OTHER_DEVICE',
                'message', 'Account active on another device. Please log out from your previous device first'
            );
        END IF;
    END IF;

    UPDATE public.students
    SET active_session_token = v_clean_token,
        session_token = v_clean_token,
        device_id = v_clean_device,
        last_login_at = v_now,
        last_active_at = v_now,
        updated_at = v_now
    WHERE phone_number = v_rec.phone_number;

    RETURN jsonb_build_object(
        'success', true,
        'phone_number', v_rec.phone_number,
        'full_name', v_rec.full_name,
        'grade', v_rec.grade,
        'stream', v_rec.stream,
        'active_session_token', v_clean_token,
        'device_id', v_clean_device,
        'unlocked_packages', to_jsonb(COALESCE(v_rec.unlocked_packages, '{}'::TEXT[])),
        'subscription_status', v_rec.subscription_status,
        'subscription_activated_at', v_rec.subscription_activated_at,
        'subscription_expires_at', v_rec.subscription_expires_at,
        'last_package_update', v_rec.last_package_update,
        'is_active', v_rec.is_active,
        'is_admin', COALESCE(v_rec.is_admin, false)
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.logout_student_strict(
    p_phone_number TEXT,
    p_session_token TEXT,
    p_device_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_norm_phone TEXT;
    v_clean_token TEXT;
    v_clean_device TEXT;
    v_rec public.students%ROWTYPE;
    v_now TIMESTAMPTZ := timezone('utc'::text, now());
BEGIN
    v_norm_phone := public.normalize_ethiopian_phone(p_phone_number);
    v_clean_token := trim(COALESCE(p_session_token, ''));
    v_clean_device := trim(COALESCE(p_device_id, ''));

    SELECT * INTO v_rec
    FROM public.students
    WHERE public.normalize_ethiopian_phone(phone_number) = v_norm_phone
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', true);
    END IF;

    IF (v_clean_token <> '' AND (v_rec.active_session_token = v_clean_token OR v_rec.session_token = v_clean_token))
       OR (v_clean_device <> '' AND v_rec.device_id = v_clean_device) THEN
        UPDATE public.students
        SET active_session_token = NULL,
            session_token = NULL,
            device_id = NULL,
            updated_at = v_now
        WHERE phone_number = v_rec.phone_number;

        RETURN jsonb_build_object('success', true);
    END IF;

    RETURN jsonb_build_object(
        'success', false,
        'error_code', 'UNAUTHORIZED_LOGOUT',
        'message', 'Only the active device session can log out.'
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.validate_student_session(
    p_phone_number TEXT,
    p_session_token TEXT,
    p_device_id TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_norm_phone TEXT;
    v_clean_token TEXT;
    v_clean_device TEXT;
    v_rec public.students%ROWTYPE;
    v_remote_token TEXT;
    v_now TIMESTAMPTZ := timezone('utc'::text, now());
BEGIN
    v_norm_phone := public.normalize_ethiopian_phone(p_phone_number);
    v_clean_token := trim(COALESCE(p_session_token, ''));
    v_clean_device := trim(COALESCE(p_device_id, ''));

    IF v_norm_phone IS NULL OR v_norm_phone = '' OR v_clean_token = '' THEN
        RETURN jsonb_build_object('valid', false, 'status', 'not_authenticated');
    END IF;

    SELECT * INTO v_rec
    FROM public.students
    WHERE public.normalize_ethiopian_phone(phone_number) = v_norm_phone;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('valid', false, 'status', 'not_authenticated');
    END IF;

    IF COALESCE(v_rec.is_active, true) = false THEN
        RETURN jsonb_build_object('valid', false, 'status', 'account_suspended');
    END IF;

    v_remote_token := NULLIF(COALESCE(v_rec.active_session_token, v_rec.session_token, ''), '');
    IF v_remote_token IS NULL OR v_remote_token <> v_clean_token THEN
        RETURN jsonb_build_object('valid', false, 'status', 'session_revoked');
    END IF;

    IF v_rec.device_id IS NOT NULL AND trim(v_rec.device_id) <> '' AND v_clean_device <> '' AND v_rec.device_id <> v_clean_device THEN
        RETURN jsonb_build_object('valid', false, 'status', 'session_revoked');
    END IF;

    UPDATE public.students
    SET last_active_at = v_now
    WHERE phone_number = v_rec.phone_number;

    RETURN jsonb_build_object(
        'valid', true,
        'status', 'valid',
        'phone_number', v_rec.phone_number,
        'full_name', v_rec.full_name,
        'grade', v_rec.grade,
        'stream', v_rec.stream,
        'unlocked_packages', to_jsonb(COALESCE(v_rec.unlocked_packages, '{}'::TEXT[])),
        'subscription_status', v_rec.subscription_status,
        'subscription_activated_at', v_rec.subscription_activated_at,
        'subscription_expires_at', v_rec.subscription_expires_at,
        'is_active', v_rec.is_active,
        'is_admin', COALESCE(v_rec.is_admin, false)
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.toggle_student_home_like(
    p_phone_number TEXT,
    p_liked BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_norm_phone TEXT;
    v_rec public.students%ROWTYPE;
    v_now TIMESTAMPTZ := timezone('utc'::text, now());
    v_new_count INTEGER;
BEGIN
    v_norm_phone := public.normalize_ethiopian_phone(p_phone_number);
    IF v_norm_phone IS NULL OR v_norm_phone = '' THEN
        RETURN jsonb_build_object('success', false, 'liked_app', p_liked, 'likes_count', 0);
    END IF;

    SELECT * INTO v_rec
    FROM public.students
    WHERE public.normalize_ethiopian_phone(phone_number) = v_norm_phone
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'liked_app', p_liked, 'likes_count', 0);
    END IF;

    v_new_count := CASE
        WHEN p_liked THEN COALESCE(v_rec.likes_count, 0) + 1
        ELSE COALESCE(v_rec.likes_count, 0)
    END;

    UPDATE public.students
    SET liked_app = p_liked,
        likes_count = v_new_count,
        last_liked_at = v_now,
        updated_at = v_now
    WHERE phone_number = v_rec.phone_number;

    RETURN jsonb_build_object(
        'success', true,
        'liked_app', p_liked,
        'likes_count', v_new_count
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_phone_registered(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.register_student_strict(TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.login_student_strict(TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.logout_student_strict(TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.validate_student_session(TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.toggle_student_home_like(TEXT, BOOLEAN) TO anon, authenticated;

-- ==============================================================================
-- PAYMENT VERIFICATION HELPERS ON unified feedback_reports (type = 'payment_receipt')
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.resolve_package_id_from_submission(
    p_package_type TEXT,
    p_grade INTEGER DEFAULT 9
)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
AS $$
BEGIN
    RETURN public.normalize_package_id(p_package_type, p_grade);
END;
$$;

CREATE OR REPLACE FUNCTION public.sync_student_on_payment_approval()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_pkg TEXT;
    v_phone TEXT;
    v_grade INTEGER;
BEGIN
    IF NEW.type = 'payment_receipt'
       AND NEW.status = 'approved'
       AND (TG_OP = 'INSERT' OR COALESCE(OLD.status, '') <> 'approved') THEN
        v_phone := COALESCE(NULLIF(trim(NEW.user_phone), ''), trim(NEW.author_phone));
        v_grade := COALESCE(NEW.grade_int, 9);
        v_pkg := public.resolve_package_id_from_submission(NEW.package_type, v_grade);

        IF NEW.verified_at IS NULL THEN
            UPDATE public.feedback_reports
            SET verified_at = timezone('utc'::text, now())
            WHERE id = NEW.id AND verified_at IS NULL;
        END IF;

        IF v_phone IS NOT NULL AND v_phone <> '' THEN
            PERFORM public.activate_student_package(
                p_phone_number := v_phone,
                p_package_id := v_pkg,
                p_code := 'PAY_' || COALESCE(NULLIF(NEW.transaction_ref, ''), NEW.id),
                p_duration_days := 365
            );
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_student_on_payment_approval ON public.feedback_reports;
CREATE TRIGGER trg_sync_student_on_payment_approval
    AFTER INSERT OR UPDATE OF status ON public.feedback_reports
    FOR EACH ROW
    EXECUTE FUNCTION public.sync_student_on_payment_approval();

CREATE OR REPLACE FUNCTION public.approve_payment_submission(
    p_submission_id TEXT,
    p_admin_notes TEXT DEFAULT 'ክፍያዎ ተረጋግጦ ጥቅልዎ በተሳካ ሁኔታ ተከፍቷል!'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_sub RECORD;
    v_pkg TEXT;
    v_phone TEXT;
    v_act_res JSONB;
BEGIN
    SELECT * INTO v_sub
    FROM public.feedback_reports
    WHERE id = p_submission_id AND type = 'payment_receipt';

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'የክፍያ መዝገቡ አልተገኘም።');
    END IF;

    v_phone := COALESCE(NULLIF(trim(v_sub.user_phone), ''), trim(v_sub.author_phone));
    v_pkg := public.resolve_package_id_from_submission(v_sub.package_type, COALESCE(v_sub.grade_int, 9));

    UPDATE public.feedback_reports
    SET
        status = 'approved',
        verified_at = timezone('utc'::text, now()),
        admin_notes = COALESCE(NULLIF(trim(p_admin_notes), ''), 'ክፍያዎ ተረጋግጦ ጥቅልዎ በተሳካ ሁኔታ ተከፍቷል!'),
        updated_at = timezone('utc'::text, now())
    WHERE id = p_submission_id;

    v_act_res := public.activate_student_package(
        p_phone_number := v_phone,
        p_package_id := v_pkg,
        p_code := 'PAY_' || COALESCE(NULLIF(v_sub.transaction_ref, ''), v_sub.id),
        p_duration_days := 365
    );

    RETURN jsonb_build_object(
        'success', true,
        'message', 'ክፍያው ጸድቋል፤ የተማሪው ጥቅል በዳታቤዝ ተከፍቷል!',
        'status', 'approved',
        'unlocked_package', v_pkg,
        'student_upgrade', v_act_res
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.reject_payment_submission(
    p_submission_id TEXT,
    p_reason TEXT DEFAULT 'የትራንዛክሽን ቁጥሩ ወይም ደረሰኙ ትክክል አይደለም። እባክዎ እንደገና ይላኩ።'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
    UPDATE public.feedback_reports
    SET
        status = 'rejected',
        verified_at = timezone('utc'::text, now()),
        admin_notes = p_reason,
        updated_at = timezone('utc'::text, now())
    WHERE id = p_submission_id AND type = 'payment_receipt';

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'የክፍያ መዝገቡ አልተገኘም።');
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'message', 'ክፍያው ውድቅ ተደርጓል፤ ለተማሪው ማብራሪያ ተልኳል።',
        'status', 'rejected'
    );
END;
$$;

GRANT EXECUTE ON FUNCTION public.resolve_package_id_from_submission(TEXT, INTEGER) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.approve_payment_submission(TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reject_payment_submission(TEXT, TEXT) TO anon, authenticated;

-- ==============================================================================
-- ROW LEVEL SECURITY (RLS) FOR ALL 6 TABLES
-- ==============================================================================
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.short_notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_learning_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.feedback_reports ENABLE ROW LEVEL SECURITY;

-- 1. students (strict RPC-only access)
DROP POLICY IF EXISTS "Students Block Direct Select" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Insert" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Update" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Delete" ON public.students;
CREATE POLICY "Students Block Direct Select" ON public.students FOR SELECT USING (false);
CREATE POLICY "Students Block Direct Insert" ON public.students FOR INSERT WITH CHECK (false);
CREATE POLICY "Students Block Direct Update" ON public.students FOR UPDATE USING (false) WITH CHECK (false);
CREATE POLICY "Students Block Direct Delete" ON public.students FOR DELETE USING (false);

-- 2. videos
DROP POLICY IF EXISTS "Public Read Videos" ON public.videos;
CREATE POLICY "Public Read Videos" ON public.videos FOR SELECT USING (true);

-- 3. short_notes
DROP POLICY IF EXISTS "Public Read Short Notes" ON public.short_notes;
CREATE POLICY "Public Read Short Notes" ON public.short_notes FOR SELECT USING (true);

-- 4. questions
DROP POLICY IF EXISTS "Public Read Questions" ON public.questions;
CREATE POLICY "Public Read Questions" ON public.questions FOR SELECT USING (true);

-- 5. student_learning_progress
DROP POLICY IF EXISTS "Allow Public Insert Progress" ON public.student_learning_progress;
DROP POLICY IF EXISTS "Allow Public Select Progress" ON public.student_learning_progress;
DROP POLICY IF EXISTS "Allow Public Update Progress" ON public.student_learning_progress;
CREATE POLICY "Allow Public Insert Progress" ON public.student_learning_progress FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow Public Select Progress" ON public.student_learning_progress FOR SELECT USING (true);
CREATE POLICY "Allow Public Update Progress" ON public.student_learning_progress FOR UPDATE USING (true) WITH CHECK (true);

-- 6. feedback_reports
DROP POLICY IF EXISTS "Allow Public Insert Reports" ON public.feedback_reports;
DROP POLICY IF EXISTS "Allow Public Select Reports" ON public.feedback_reports;
DROP POLICY IF EXISTS "Allow Public Update Reports" ON public.feedback_reports;
CREATE POLICY "Allow Public Insert Reports" ON public.feedback_reports FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow Public Select Reports" ON public.feedback_reports FOR SELECT USING (true);
CREATE POLICY "Allow Public Update Reports" ON public.feedback_reports FOR UPDATE USING (true) WITH CHECK (true);
