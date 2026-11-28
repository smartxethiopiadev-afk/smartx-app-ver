-- ==============================================================================
-- ETHIO CONCEPT CENTER (ኢትዮ ፅንሰ ሀሳብ ማዕከል)
-- CONSOLIDATED 6-TABLE PRODUCTION SUPABASE / POSTGRESQL SCHEMA
--
-- Consolidated to EXACTLY 6 Tables:
--   1. public.students           - Student accounts, credentials, session lock & unlocked packages
--   2. public.learning_contents  - Videos, Short Notes (PDF), Tutorials (How to Start/Motivation),
--                                  Announcements & Dynamic Price Plan containers (NO price sample data)
--   3. public.questions          - Practice Questions, Unit Exam Questions & Grade 12 Entrance Exams
--   4. public.student_progress   - Student Learning Progress, Leaderboard & Download Analytics
--   5. public.payment_submissions- Student payment receipts, verification workflow & auto-unlock trigger
--   6. public.feedback_reports   - App feedback, content issues, question reports & payment backups
--
-- Auth & Session Lifecycle:
--   * Register creates the student record WITHOUT any session token or device lock.
--   * Login succeeds on the SAME device (syncing/updating packages) OR on another device once logged out.
--   * Login from a different device while an active session exists is blocked.
--   * Logout deletes active_session_token, session_token, and device_id completely.
-- ==============================================================================

-- 1. DROP LEGACY / REDUNDANT TABLES & VIEWS SO ONLY 6 TABLES REMAIN
DROP VIEW IF EXISTS public.quizzes CASCADE;
DROP TABLE IF EXISTS public.worksheets CASCADE;
DROP TABLE IF EXISTS public.activation_codes CASCADE;
DROP TABLE IF EXISTS public.packages CASCADE;
DROP TABLE IF EXISTS public.subscriptions CASCADE;
DROP TABLE IF EXISTS public.video_favorites CASCADE;
DROP TABLE IF EXISTS public.videos CASCADE;
DROP TABLE IF EXISTS public.short_notes CASCADE;
DROP TABLE IF EXISTS public.practice_questions CASCADE;
DROP TABLE IF EXISTS public.app_tutorials CASCADE;
DROP TABLE IF EXISTS public.student_learning_progress CASCADE;
DROP TABLE IF EXISTS public.download_analytics CASCADE;
DROP TABLE IF EXISTS public.price_plans CASCADE;
DROP TABLE IF EXISTS public.question_reports CASCADE;
DROP TABLE IF EXISTS public.exam_questions CASCADE;
DROP TABLE IF EXISTS public.app_announcements CASCADE;

-- EXTENSIONS
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ==============================================================================
-- HELPER FUNCTIONS
-- ==============================================================================

-- Immutable Ethiopian Phone Normalizer (09... / +2519... / 2519... -> 09...)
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

-- Canonical Package ID Normalizer (One Package = One Canonical ID)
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

-- ==============================================================================
-- TABLE 1: public.students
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

    subscription_status TEXT NOT NULL DEFAULT 'free' CHECK (subscription_status IN ('free', 'active', 'expired', 'trial')),
    subscription_activated_at TIMESTAMPTZ,
    subscription_expires_at TIMESTAMPTZ,
    subscription_duration_days INTEGER DEFAULT 365,
    activation_code TEXT,
    unlocked_packages TEXT[] NOT NULL DEFAULT '{}',
    last_package_update TIMESTAMPTZ,
    favorite_video_ids TEXT[] NOT NULL DEFAULT '{}',

    is_active BOOLEAN NOT NULL DEFAULT true,
    is_admin BOOLEAN NOT NULL DEFAULT false,
    last_login_at TIMESTAMPTZ,
    last_active_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    CONSTRAINT uq_students_phone_number UNIQUE (phone_number)
);

ALTER TABLE public.students
    ADD COLUMN IF NOT EXISTS active_session_token TEXT,
    ADD COLUMN IF NOT EXISTS device_id TEXT,
    ADD COLUMN IF NOT EXISTS favorite_video_ids TEXT[] NOT NULL DEFAULT '{}',
    ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT false;

ALTER TABLE public.students
    ALTER COLUMN last_login_at DROP DEFAULT;

DO $$
BEGIN
    ALTER TABLE public.students
        ADD CONSTRAINT uq_students_phone_number UNIQUE (phone_number);
EXCEPTION
    WHEN duplicate_table THEN NULL;
    WHEN duplicate_object THEN NULL;
END $$;

CREATE INDEX IF NOT EXISTS idx_students_phone ON public.students (phone_number);
CREATE UNIQUE INDEX IF NOT EXISTS idx_students_normalized_phone_unique
    ON public.students (public.normalize_ethiopian_phone(phone_number));
CREATE INDEX IF NOT EXISTS idx_students_session_token ON public.students (session_token);
CREATE INDEX IF NOT EXISTS idx_students_active_session ON public.students (phone_number, active_session_token, device_id);
CREATE INDEX IF NOT EXISTS idx_students_grade ON public.students (grade);
CREATE INDEX IF NOT EXISTS idx_students_sub_status ON public.students (subscription_status);
CREATE INDEX IF NOT EXISTS idx_students_expires ON public.students (subscription_expires_at);

-- ==============================================================================
-- TABLE 2: public.learning_contents
-- Consolidated: videos + short_notes + app_tutorials + app_announcements + price_plans
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.learning_contents (
    id TEXT PRIMARY KEY,
    content_type TEXT NOT NULL DEFAULT 'video'
        CHECK (content_type IN ('video', 'short_note', 'how_to_start', 'motivation', 'app_tutorial', 'announcement', 'price_plan')),
    video_type TEXT,
    grade INTEGER CHECK (grade IS NULL OR grade IN (9, 10, 11, 12)),
    subject TEXT DEFAULT 'General',
    unit_number INTEGER NOT NULL DEFAULT 1,
    part_number INTEGER NOT NULL DEFAULT 1,
    title TEXT NOT NULL,
    description TEXT,
    summary TEXT,
    cover_image_url TEXT,
    thumbnail_url TEXT,
    video_url TEXT,
    play_link TEXT,
    download_url TEXT,
    youtube_video_id TEXT,
    storage_path TEXT,
    duration_text TEXT DEFAULT '18 mins',
    pdf_url TEXT,
    page_count INTEGER DEFAULT 1,
    file_size_mb NUMERIC(5, 2) DEFAULT 1.5,
    package_id TEXT,
    price_etb NUMERIC(10, 2) DEFAULT 0.0,
    html_content TEXT,
    price_plan_html TEXT,
    bank_account_info TEXT,
    telegram_admin_url TEXT DEFAULT '',
    category TEXT DEFAULT 'general',
    link_url TEXT,
    link_label TEXT,
    order_index INTEGER NOT NULL DEFAULT 1,
    is_downloadable BOOLEAN NOT NULL DEFAULT true,
    is_free BOOLEAN NOT NULL DEFAULT false,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_learning_contents_type ON public.learning_contents (content_type, is_active, order_index);
CREATE INDEX IF NOT EXISTS idx_learning_contents_lookup ON public.learning_contents (content_type, grade, subject, unit_number, part_number);
CREATE INDEX IF NOT EXISTS idx_learning_contents_package ON public.learning_contents (package_id) WHERE package_id IS NOT NULL;

-- ==============================================================================
-- TABLE 3: public.questions
-- Consolidated: practice_questions + exam_questions + quizzes
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.questions (
    id TEXT PRIMARY KEY,
    question_category TEXT NOT NULL DEFAULT 'practice'
        CHECK (question_category IN ('practice', 'exam', 'entrance_12')),
    grade INTEGER NOT NULL DEFAULT 12 CHECK (grade IN (9, 10, 11, 12)),
    stream TEXT DEFAULT 'General',
    subject TEXT NOT NULL,
    unit_number INTEGER DEFAULT 1,
    question_number INTEGER NOT NULL DEFAULT 1,
    order_index INTEGER NOT NULL DEFAULT 1,
    question_type TEXT NOT NULL DEFAULT 'multipleChoice',
    question_text TEXT NOT NULL,
    question_html TEXT,
    question_image_url TEXT,
    options JSONB NOT NULL DEFAULT '[]'::jsonb,
    matching_pairs JSONB,
    correct_answer TEXT,
    explanation TEXT,
    explanation_html TEXT,
    year TEXT,
    exam_category TEXT DEFAULT 'unit_practice',
    topic TEXT,
    difficulty TEXT DEFAULT 'medium',
    time_limit_seconds INTEGER DEFAULT 60,
    is_free BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_questions_practice_lookup
    ON public.questions (question_category, grade, subject, unit_number, question_number);
CREATE INDEX IF NOT EXISTS idx_questions_exam_lookup
    ON public.questions (question_category, grade, stream, subject, order_index);

-- ==============================================================================
-- TABLE 4: public.student_progress
-- Consolidated: student_learning_progress + download_analytics
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.student_progress (
    id TEXT PRIMARY KEY,
    record_type TEXT NOT NULL DEFAULT 'progress' CHECK (record_type IN ('progress', 'download')),
    student_phone TEXT NOT NULL,
    student_name TEXT DEFAULT 'Student',
    grade INTEGER NOT NULL DEFAULT 9 CHECK (grade IN (9, 10, 11, 12)),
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
    study_streak_days INTEGER DEFAULT 1,
    composite_mastery INTEGER DEFAULT 0,
    mastery_level TEXT DEFAULT 'needs_work',
    report TEXT DEFAULT '',

    -- Download analytics fields (when record_type = 'download')
    unit_number INTEGER DEFAULT 1,
    content_type TEXT,
    item_title TEXT,
    question_count INTEGER DEFAULT 0,
    downloaded_at TIMESTAMPTZ,

    last_activity_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_student_progress_type ON public.student_progress (record_type, student_phone);
CREATE INDEX IF NOT EXISTS idx_student_progress_grade ON public.student_progress (record_type, grade, composite_mastery DESC);
CREATE INDEX IF NOT EXISTS idx_student_progress_leaderboard
    ON public.student_progress (record_type, grade, subject, exam_12_score DESC, exam_12_time_seconds ASC);

-- ==============================================================================
-- TABLE 5: public.payment_submissions
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.payment_submissions (
    id TEXT PRIMARY KEY,
    user_phone TEXT NOT NULL,
    student_name TEXT,
    grade INTEGER NOT NULL DEFAULT 9,
    package_type TEXT NOT NULL DEFAULT 'all_subjects',
    payment_method TEXT NOT NULL CHECK (payment_method IN ('telebirr', 'cbe', 'bank_transfer')),
    transaction_ref TEXT NOT NULL,
    receipt_image_url TEXT,
    amount_paid NUMERIC(10, 2) DEFAULT 0.0,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    verified_at TIMESTAMPTZ,
    admin_notes TEXT
);

CREATE INDEX IF NOT EXISTS idx_payment_submissions_phone ON public.payment_submissions (user_phone);
CREATE INDEX IF NOT EXISTS idx_payment_submissions_status ON public.payment_submissions (status);
CREATE INDEX IF NOT EXISTS idx_payment_submissions_ref ON public.payment_submissions (transaction_ref);

-- ==============================================================================
-- TABLE 6: public.feedback_reports
-- Consolidated: feedback_reports + question_reports
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.feedback_reports (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL DEFAULT 'report',
    category TEXT NOT NULL DEFAULT 'General',
    rating INTEGER DEFAULT 5,
    grade TEXT DEFAULT 'All Grades',
    subject TEXT DEFAULT 'General',
    unit_number INTEGER DEFAULT 1,
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    author_name TEXT DEFAULT 'Student',
    author_phone TEXT DEFAULT '',
    urgency TEXT DEFAULT 'normal',
    status TEXT DEFAULT 'under_review',
    admin_notes TEXT DEFAULT '',

    -- Question error report fields (when type = 'question_report')
    question_id TEXT,
    stream TEXT,
    question_number INTEGER,
    question_excerpt TEXT,
    report_reason TEXT,

    resolved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.feedback_reports
    ADD COLUMN IF NOT EXISTS question_id TEXT,
    ADD COLUMN IF NOT EXISTS stream TEXT,
    ADD COLUMN IF NOT EXISTS question_number INTEGER,
    ADD COLUMN IF NOT EXISTS question_excerpt TEXT,
    ADD COLUMN IF NOT EXISTS report_reason TEXT;

DO $$
BEGIN
    ALTER TABLE public.feedback_reports DROP CONSTRAINT IF EXISTS feedback_reports_type_check;
    ALTER TABLE public.feedback_reports DROP CONSTRAINT IF EXISTS feedback_reports_status_check;
    ALTER TABLE public.feedback_reports DROP CONSTRAINT IF EXISTS feedback_reports_urgency_check;
    ALTER TABLE public.feedback_reports
        ADD CONSTRAINT feedback_reports_type_check
        CHECK (type IN ('feedback', 'report', 'question_report', 'payment_verification'));
    ALTER TABLE public.feedback_reports
        ADD CONSTRAINT feedback_reports_status_check
        CHECK (status IN ('received', 'pending', 'under_review', 'investigating', 'reviewed', 'resolved', 'dismissed', 'closed'));
    ALTER TABLE public.feedback_reports
        ADD CONSTRAINT feedback_reports_urgency_check
        CHECK (urgency IN ('minor', 'normal', 'high', 'critical'));
EXCEPTION
    WHEN others THEN NULL;
END $$;

CREATE INDEX IF NOT EXISTS idx_feedback_type ON public.feedback_reports (type);
CREATE INDEX IF NOT EXISTS idx_feedback_status ON public.feedback_reports (status);
CREATE INDEX IF NOT EXISTS idx_feedback_subject ON public.feedback_reports (subject);
CREATE INDEX IF NOT EXISTS idx_feedback_grade ON public.feedback_reports (grade);
CREATE INDEX IF NOT EXISTS idx_feedback_phone ON public.feedback_reports (author_phone);
CREATE INDEX IF NOT EXISTS idx_feedback_question ON public.feedback_reports (question_id) WHERE question_id IS NOT NULL;

-- ==============================================================================
-- STORED PROCEDURES & SECURITY RPCs
-- ==============================================================================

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
SET search_path = public, extensions
AS $$
DECLARE
    v_clean_phone TEXT;
    v_canonical_pkg TEXT;
    v_student_rec public.students%ROWTYPE;
    v_packages TEXT[];
    v_activated_at TIMESTAMPTZ := timezone('utc'::text, now());
    v_new_expires_at TIMESTAMPTZ;
    v_expires_at TIMESTAMPTZ;
    v_grade INTEGER := 9;
BEGIN
    v_clean_phone := public.normalize_ethiopian_phone(p_phone_number);
    IF v_clean_phone IS NULL OR length(v_clean_phone) < 9 THEN
        RETURN jsonb_build_object('success', false, 'message', 'ትክክለኛ ስልክ ቁጥር አይደለም።');
    END IF;

    SELECT * INTO v_student_rec
    FROM public.students
    WHERE public.normalize_ethiopian_phone(phone_number) = v_clean_phone
    FOR UPDATE;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'ተማሪው በዚህ ስልክ ቁጥር አልተመዘገበም።');
    END IF;

    v_grade := COALESCE(v_student_rec.grade, 9);
    v_canonical_pkg := public.normalize_package_id(p_package_id, v_grade);

    IF p_duration_minutes IS NOT NULL AND p_duration_minutes > 0 THEN
        v_new_expires_at := v_activated_at + (p_duration_minutes || ' minutes')::INTERVAL;
    ELSIF p_duration_days IS NOT NULL AND p_duration_days > 0 THEN
        v_new_expires_at := v_activated_at + (p_duration_days || ' days')::INTERVAL;
    ELSE
        v_new_expires_at := v_activated_at + INTERVAL '365 days';
    END IF;

    IF v_student_rec.subscription_expires_at IS NOT NULL
       AND v_student_rec.subscription_expires_at > v_new_expires_at THEN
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
SET search_path = public, extensions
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

GRANT EXECUTE ON FUNCTION public.activate_student_package(TEXT, TEXT, TEXT, INTEGER, INTEGER) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.redeem_activation_code(TEXT, TEXT) TO anon, authenticated;

-- Password Hashing Helper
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

-- REGISTER: Creates student WITHOUT holding any session_token, active_session_token, or device_id.
-- Student then logs in via Login to bind the device session & sync unlocked packages.
CREATE OR REPLACE FUNCTION public.register_student_strict(
    p_phone_number TEXT,
    p_full_name TEXT,
    p_grade INTEGER,
    p_stream TEXT,
    p_password TEXT,
    p_session_token TEXT DEFAULT NULL,
    p_device_id TEXT DEFAULT NULL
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
    v_stream TEXT;
    v_grade INTEGER;
    v_salt TEXT;
    v_hash TEXT;
    v_now TIMESTAMPTZ := timezone('utc'::text, now());
BEGIN
    v_norm_phone := public.normalize_ethiopian_phone(p_phone_number);
    v_clean_name := trim(COALESCE(p_full_name, ''));
    v_clean_pass := trim(COALESCE(p_password, ''));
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
            NULL,
            NULL,
            NULL,
            'free',
            '{}'::TEXT[],
            true,
            NULL,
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
        'active_session_token', NULL,
        'device_id', NULL,
        'unlocked_packages', '[]'::jsonb,
        'subscription_status', 'free'
    );
END;
$$;

-- LOGIN: Works on the SAME device to refresh/sync updated packages AND on a new device once logged out.
-- Only blocks if an active session token exists AND belongs to a DIFFERENT device & session.
CREATE OR REPLACE FUNCTION public.login_student_strict(
    p_phone_number TEXT,
    p_password TEXT,
    p_new_session_token TEXT,
    p_device_id TEXT,
    p_current_session_token TEXT DEFAULT NULL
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
    v_current_token TEXT;
    v_rec public.students%ROWTYPE;
    v_expected_hash TEXT;
    v_existing_token TEXT;
    v_existing_device TEXT;
    v_new_salt TEXT;
    v_now TIMESTAMPTZ := timezone('utc'::text, now());
BEGIN
    v_norm_phone := public.normalize_ethiopian_phone(p_phone_number);
    v_clean_pass := trim(COALESCE(p_password, ''));
    v_clean_token := trim(COALESCE(p_new_session_token, ''));
    v_clean_device := trim(COALESCE(p_device_id, ''));
    v_current_token := NULLIF(trim(COALESCE(p_current_session_token, '')), '');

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

    -- STRICT SINGLE-DEVICE SESSION LOCK WITH SAME-DEVICE PACKAGE SYNC SUPPORT:
    -- 1. No active session -> allow & bind this device.
    -- 2. Same device_id OR matching current_session_token -> allow same-device re-login & package refresh!
    -- 3. Active session on a genuinely different device -> block until previous device logs out.
    v_existing_token := NULLIF(trim(COALESCE(v_rec.active_session_token, v_rec.session_token, '')), '');
    v_existing_device := NULLIF(trim(COALESCE(v_rec.device_id, '')), '');

    IF v_existing_token IS NOT NULL THEN
        IF NOT (
            (v_existing_device IS NOT NULL AND v_existing_device = v_clean_device)
            OR (v_current_token IS NOT NULL AND v_existing_token = v_current_token)
        ) THEN
            RETURN jsonb_build_object(
                'success', false,
                'error_code', 'ACCOUNT_ACTIVE_ON_OTHER_DEVICE',
                'message', 'Account active on another device. Please log out from your previous device first'
            );
        END IF;
    END IF;

    -- Issue/refresh session lock on this device and return latest packages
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

-- LOGOUT: Completely clears active_session_token, session_token, and device_id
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
       OR (v_clean_device <> '' AND v_rec.device_id = v_clean_device)
       OR (v_rec.active_session_token IS NULL AND v_rec.session_token IS NULL) THEN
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

GRANT EXECUTE ON FUNCTION public.check_phone_registered(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.register_student_strict(TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.login_student_strict(TEXT, TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.logout_student_strict(TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.validate_student_session(TEXT, TEXT, TEXT) TO anon, authenticated;

-- ==============================================================================
-- PAYMENT APPROVAL TRIGGER & RPCs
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
SET search_path = public, extensions
AS $$
DECLARE
    v_pkg TEXT;
BEGIN
    IF NEW.status = 'approved' AND (TG_OP = 'INSERT' OR COALESCE(OLD.status, '') <> 'approved') THEN
        v_pkg := public.resolve_package_id_from_submission(NEW.package_type, NEW.grade);

        IF NEW.verified_at IS NULL THEN
            UPDATE public.payment_submissions
            SET verified_at = timezone('utc'::text, now())
            WHERE id = NEW.id AND verified_at IS NULL;
        END IF;

        PERFORM public.activate_student_package(
            p_phone_number := NEW.user_phone,
            p_package_id := v_pkg,
            p_code := 'PAY_' || COALESCE(NULLIF(NEW.transaction_ref, ''), NEW.id),
            p_duration_days := 365
        );
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_student_on_payment_approval ON public.payment_submissions;
CREATE TRIGGER trg_sync_student_on_payment_approval
    AFTER INSERT OR UPDATE OF status ON public.payment_submissions
    FOR EACH ROW
    EXECUTE FUNCTION public.sync_student_on_payment_approval();

CREATE OR REPLACE FUNCTION public.approve_payment_submission(
    p_submission_id TEXT,
    p_admin_notes TEXT DEFAULT 'ክፍያዎ ተረጋግጦ ጥቅልዎ በተሳካ ሁኔታ ተከፍቷል!'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
    v_sub RECORD;
    v_pkg TEXT;
    v_act_res JSONB;
BEGIN
    SELECT * INTO v_sub FROM public.payment_submissions WHERE id = p_submission_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'የክፍያ መዝገቡ አልተገኘም።');
    END IF;

    v_pkg := public.resolve_package_id_from_submission(v_sub.package_type, v_sub.grade);

    UPDATE public.payment_submissions
    SET
        status = 'approved',
        verified_at = timezone('utc'::text, now()),
        admin_notes = COALESCE(NULLIF(trim(p_admin_notes), ''), 'ክፍያዎ ተረጋግጦ ጥቅልዎ በተሳካ ሁኔታ ተከፍቷል!')
    WHERE id = p_submission_id;

    v_act_res := public.activate_student_package(
        p_phone_number := v_sub.user_phone,
        p_package_id := v_pkg,
        p_code := 'PAY_' || v_sub.transaction_ref,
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
SET search_path = public, extensions
AS $$
BEGIN
    UPDATE public.payment_submissions
    SET
        status = 'rejected',
        verified_at = timezone('utc'::text, now()),
        admin_notes = p_reason
    WHERE id = p_submission_id;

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
-- ROW LEVEL SECURITY (RLS) POLICIES FOR ALL 6 TABLES
-- ==============================================================================
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.learning_contents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_progress ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payment_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.feedback_reports ENABLE ROW LEVEL SECURITY;

-- 1. students (strictly locked to SECURITY DEFINER RPCs)
DROP POLICY IF EXISTS "Students Block Direct Select" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Insert" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Update" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Delete" ON public.students;
CREATE POLICY "Students Block Direct Select" ON public.students FOR SELECT USING (false);
CREATE POLICY "Students Block Direct Insert" ON public.students FOR INSERT WITH CHECK (false);
CREATE POLICY "Students Block Direct Update" ON public.students FOR UPDATE USING (false) WITH CHECK (false);
CREATE POLICY "Students Block Direct Delete" ON public.students FOR DELETE USING (false);

-- 2. learning_contents
DROP POLICY IF EXISTS "Public Read Learning Contents" ON public.learning_contents;
CREATE POLICY "Public Read Learning Contents" ON public.learning_contents FOR SELECT USING (is_active = true);

-- 3. questions
DROP POLICY IF EXISTS "Public Read Questions" ON public.questions;
CREATE POLICY "Public Read Questions" ON public.questions FOR SELECT USING (true);

-- 4. student_progress
DROP POLICY IF EXISTS "Allow Public Insert Progress" ON public.student_progress;
DROP POLICY IF EXISTS "Allow Public Select Progress" ON public.student_progress;
DROP POLICY IF EXISTS "Allow Public Update Progress" ON public.student_progress;
CREATE POLICY "Allow Public Insert Progress" ON public.student_progress FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow Public Select Progress" ON public.student_progress FOR SELECT USING (true);
CREATE POLICY "Allow Public Update Progress" ON public.student_progress FOR UPDATE USING (true) WITH CHECK (true);

-- 5. payment_submissions
DROP POLICY IF EXISTS "Allow public select for payment_submissions" ON public.payment_submissions;
DROP POLICY IF EXISTS "Allow public insert for payment_submissions" ON public.payment_submissions;
DROP POLICY IF EXISTS "Allow public update for payment_submissions" ON public.payment_submissions;
CREATE POLICY "Allow public select for payment_submissions" ON public.payment_submissions FOR SELECT USING (true);
CREATE POLICY "Allow public insert for payment_submissions" ON public.payment_submissions FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow public update for payment_submissions" ON public.payment_submissions FOR UPDATE USING (true);

-- 6. feedback_reports
DROP POLICY IF EXISTS "Allow Public Insert Reports" ON public.feedback_reports;
DROP POLICY IF EXISTS "Allow Public Select Reports" ON public.feedback_reports;
DROP POLICY IF EXISTS "Allow Public Update Reports" ON public.feedback_reports;
CREATE POLICY "Allow Public Insert Reports" ON public.feedback_reports FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow Public Select Reports" ON public.feedback_reports FOR SELECT USING (true);
CREATE POLICY "Allow Public Update Reports" ON public.feedback_reports FOR UPDATE USING (true) WITH CHECK (true);

-- ==============================================================================
-- SAMPLE SEED DATA (CLEAN, ZERO PRICE SAMPLE DATA)
-- ==============================================================================

-- 1. TABLE: learning_contents (Tutorial + Curriculum Videos + Short Notes + Announcement; NO price sample data)
INSERT INTO public.learning_contents (
    id, content_type, video_type, grade, subject, unit_number, part_number,
    title, summary, cover_image_url, thumbnail_url, video_url, play_link,
    pdf_url, page_count, duration_text, category, link_label,
    price_plan_html, bank_account_info, telegram_admin_url, order_index, is_free, is_active
) VALUES
(
    'tut_how_to_start_01', 'how_to_start', 'how_to_start', NULL, 'Tutorial', 1, 1,
    'እንዴት እንደሚጀመር - የመተግበሪያው አጠቃቀም ሙሉ መመሪያ (How to Start)',
    'የመተግበሪያው አጠቃቀም፣ ምዝገባ፣ መግቢያ እና ትምህርቶችን እንዴት ማግኘት እንደሚቻል የሚያሳይ መመሪያ።',
    'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?w=800&auto=format&fit=crop&q=80',
    'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?w=800&auto=format&fit=crop&q=80',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    NULL, 1, '4 mins', 'tutorial', NULL,
    NULL, 'CBE Bank: 1000xxxxxxxxx (Ethio Concept Center)\nTelebirr: 09xxxxxxxx (Ethio Concept Center)', '',
    1, true, true
),
(
    'g12_math_u1_p1', 'video', NULL, 12, 'Mathematics', 1, 1,
    'Unit 1: Sequences and Series - Part 1 (Arithmetic Progressions)',
    'Grade 12 Mathematics Unit 1 Part 1 lesson video.',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    NULL, 1, '22 mins', 'curriculum', NULL,
    NULL, NULL, '', 1, true, true
),
(
    'g12_math_u1_p2', 'video', NULL, 12, 'Mathematics', 1, 2,
    'Unit 1: Sequences and Series - Part 2 (Geometric Progressions)',
    'Grade 12 Mathematics Unit 1 Part 2 lesson video.',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    NULL, 1, '25 mins', 'curriculum', NULL,
    NULL, NULL, '', 2, true, true
),
(
    'g12_math_u2_p1', 'video', NULL, 12, 'Mathematics', 2, 1,
    'Unit 2: Introduction to Calculus - Part 1 (Limits & Continuity)',
    'Grade 12 Mathematics Unit 2 Part 1 lesson video.',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1200&auto=format&fit=crop&q=85',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=800&auto=format&fit=crop&q=80',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
    NULL, 1, '26 mins', 'curriculum', NULL,
    NULL, NULL, '', 1, false, true
),
(
    'g12_math_u1_note', 'short_note', NULL, 12, 'Mathematics', 1, 1,
    'Unit 1: Sequences & Series - High Yield Summary',
    'የአሪቲሜቲክ እና የጂኦሜትሪክ ቅደም ተከተሎች አጠቃላይ ማጠቃለያ ቀመሮች እና አጫጭር መንገዶች።',
    NULL, NULL, NULL, NULL,
    'https://raw.githubusercontent.com/mozilla/pdf.js/ba2edeae/web/compressed.tracemonkey-pldi-09.pdf',
    14, 'PDF Note', 'notes', NULL,
    NULL, NULL, '', 1, true, true
),
(
    'g12_math_u2_note', 'short_note', NULL, 12, 'Mathematics', 2, 1,
    'Unit 2: Introduction to Calculus - High Yield Summary',
    'የሊሚትስ እና የኮንቲኒዩቲ መሰረታዊ ቀመሮችና የማትሪክ ፈተና ቁልፍ ነጥቦች።',
    NULL, NULL, NULL, NULL,
    'https://raw.githubusercontent.com/mozilla/pdf.js/ba2edeae/web/compressed.tracemonkey-pldi-09.pdf',
    18, 'PDF Note', 'notes', NULL,
    NULL, NULL, '', 2, false, true
),
(
    'home_banner_01', 'announcement', NULL, NULL, 'General', 1, 1,
    'Ethio Concept Center Highlight 1',
    'Home page promotional banner 1.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021352_734.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021352_734.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 1, true, true
),
(
    'home_banner_02', 'announcement', NULL, NULL, 'General', 1, 2,
    'Ethio Concept Center Highlight 2',
    'Home page promotional banner 2.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021357_668.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021357_668.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 2, true, true
),
(
    'home_banner_03', 'announcement', NULL, NULL, 'General', 1, 3,
    'Ethio Concept Center Highlight 3',
    'Home page promotional banner 3.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021400_258.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021400_258.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 3, true, true
),
(
    'home_banner_04', 'announcement', NULL, NULL, 'General', 1, 4,
    'Ethio Concept Center Highlight 4',
    'Home page promotional banner 4.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021402_864.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021402_864.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 4, true, true
),
(
    'home_banner_05', 'announcement', NULL, NULL, 'General', 1, 5,
    'Ethio Concept Center Highlight 5',
    'Home page promotional banner 5.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021405_142.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021405_142.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 5, true, true
),
(
    'home_banner_06', 'announcement', NULL, NULL, 'General', 1, 6,
    'Ethio Concept Center Highlight 6',
    'Home page promotional banner 6.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021406_916.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021406_916.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 6, true, true
),
(
    'home_banner_07', 'announcement', NULL, NULL, 'General', 1, 7,
    'Ethio Concept Center Highlight 7',
    'Home page promotional banner 7.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021408_614.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021408_614.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 7, true, true
),
(
    'home_banner_08', 'announcement', NULL, NULL, 'General', 1, 8,
    'Ethio Concept Center Highlight 8',
    'Home page promotional banner 8.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021410_173.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021410_173.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 8, true, true
),
(
    'home_banner_09', 'announcement', NULL, NULL, 'General', 1, 9,
    'Ethio Concept Center Highlight 9',
    'Home page promotional banner 9.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021412_109.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021412_109.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 9, true, true
),
(
    'home_banner_10', 'announcement', NULL, NULL, 'General', 1, 10,
    'Ethio Concept Center Highlight 10',
    'Home page promotional banner 10.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021414_081.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021414_081.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 10, true, true
),
(
    'home_banner_11', 'announcement', NULL, NULL, 'General', 1, 11,
    'Ethio Concept Center Highlight 11',
    'Home page promotional banner 11.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021416_169.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021416_169.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 11, true, true
),
(
    'home_banner_12', 'announcement', NULL, NULL, 'General', 1, 12,
    'Ethio Concept Center Highlight 12',
    'Home page promotional banner 12.',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021417_505.jpg',
    'https://hvohweprzfkhqrcrtepw.supabase.co/storage/v1/object/public/thumbnails/IMG_20261017_021417_505.jpg',
    NULL, NULL, NULL, 1, 'Banner', 'home_banner', NULL,
    NULL, NULL, '', 12, true, true
)
ON CONFLICT (id) DO UPDATE SET
    content_type = EXCLUDED.content_type,
    title = EXCLUDED.title,
    summary = EXCLUDED.summary,
    cover_image_url = EXCLUDED.cover_image_url,
    thumbnail_url = EXCLUDED.thumbnail_url,
    category = EXCLUDED.category,
    order_index = EXCLUDED.order_index,
    price_plan_html = EXCLUDED.price_plan_html,
    is_free = EXCLUDED.is_free,
    is_active = EXCLUDED.is_active;

-- 2. TABLE: questions (Sample Practice + Entrance Exam Questions)
INSERT INTO public.questions (
    id, question_category, grade, stream, subject, unit_number, question_number, order_index,
    question_type, question_text, options, correct_answer, explanation, exam_category, difficulty, is_free
) VALUES
(
    'pq_g12_math_u1_01', 'practice', 12, 'General', 'Mathematics', 1, 1, 1, 'multipleChoice',
    'What is the common difference (d) of the arithmetic progression: 5, 11, 17, 23, ...?',
    '[{"key": "A", "text": "4", "is_correct": false}, {"key": "B", "text": "6", "is_correct": true}, {"key": "C", "text": "5", "is_correct": false}, {"key": "D", "text": "7", "is_correct": false}]'::jsonb,
    'B', 'The common difference d = 11 - 5 = 6.', 'unit_practice', 'easy', true
),
(
    'eq_g12_nat_phys_01', 'entrance_12', 12, 'Natural', 'Physics', 1, 1, 1, 'multipleChoice',
    'Which physical law states that the net force on an object equals its mass multiplied by its acceleration?',
    '[{"key": "A", "text": "Newton First Law", "is_correct": false}, {"key": "B", "text": "Newton Second Law", "is_correct": true}, {"key": "C", "text": "Newton Third Law", "is_correct": false}, {"key": "D", "text": "Law of Gravitation", "is_correct": false}]'::jsonb,
    'B', 'Newton second law states F_net = m * a.', 'entrance_12', 'easy', true
)
ON CONFLICT (id) DO UPDATE SET
    question_text = EXCLUDED.question_text,
    is_free = EXCLUDED.is_free;

-- 3. TABLE: student_progress (Sample Student Progress Row)
INSERT INTO public.student_progress (
    id, record_type, student_phone, student_name, grade, subject,
    total_units, notes_downloaded, practice_questions_solved, practice_accuracy,
    exam_attempts, exam_average_score, exam_12_score, exam_12_time_seconds,
    exam_12_correct_count, exam_12_total_questions, exam_12_stream,
    videos_watched, study_streak_days, composite_mastery, mastery_level, report
) VALUES
(
    'seed_01_g12_mathematics', 'progress', '0900000001', 'Abebe Kebede', 12, 'Mathematics',
    6, 6, 60, 94, 4, 91, 92, 1840, 55, 60, 'Natural',
    6, 14, 93, 'mastered', 'Strong consistency across practice and entrance mock exams.'
)
ON CONFLICT (id) DO NOTHING;

-- 4. TABLE: payment_submissions (Sample Receipt Rows WITHOUT Price Sample Amounts)
INSERT INTO public.payment_submissions (
    id, user_phone, student_name, grade, package_type, payment_method,
    transaction_ref, amount_paid, status, submitted_at, verified_at, admin_notes
) VALUES
(
    'pay_1001_demo', '0900000001', 'Student Demo 1', 12, 'pkg_grade_12',
    'telebirr', 'TELE_4982194821', 0.00, 'pending',
    timezone('utc'::text, now()) - interval '30 minutes', NULL, NULL
)
ON CONFLICT (id) DO NOTHING;

-- 5. TABLE: feedback_reports (Sample Report Row)
INSERT INTO public.feedback_reports (
    id, type, category, rating, grade, subject, unit_number,
    title, description, author_name, author_phone, urgency, status
) VALUES
(
    '#ECC-1001', 'feedback', 'App Experience', 5, 'Grade 12', 'Mathematics', 1,
    'Smooth offline short notes',
    'Downloaded Unit 1 short notes quickly and opened them offline.',
    'Abebe Kebede', '0900000001', 'normal', 'resolved'
)
ON CONFLICT (id) DO NOTHING;

-- ==============================================================================
-- VERIFICATION QUERIES (Confirms ONLY 6 tables exist in public schema)
-- ==============================================================================
SELECT tablename
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY tablename;
