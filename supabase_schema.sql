-- ==============================================================================
-- ETHIO CONCEPT CENTER (ኢትዮ ፅንሰ ሀሳብ ማዕከል)
-- CONSOLIDATED 6-TABLE PRODUCTION SUPABASE / POSTGRESQL DATABASE SCHEMA
--
-- የተጠቃለሉ 6 ዋና ዋና ሠንጠረዦች (Consolidated to Exactly 6 Tables):
-- 1. students                  - ተማሪዎች፣ Authentication፣ Single-Device Session Lock፣ Subscriptions & Favorites
-- 2. learning_materials        - ቪዲዮዎች፣ Short Notes (PDF)፣ App Tutorials/Motivation፣ Announcements እና Price Plans
-- 3. questions                 - የልምምድ (Practice) እና የፈተና (Exam) ጥያቄዎች በሙሉ (question_mode: 'practice' | 'exam')
-- 4. student_learning_progress - የተማሪዎች የትምህርት እድገት፣ Grade 12 Leaderboard እና Download Analytics
-- 5. feedback_reports          - አስተያየቶች፣ የመተግበሪያ ሪፖርቶች እና የፈተና ጥያቄ ስህተት ሪፖርቶች
-- 6. payment_submissions       - የክፍያ ደረሰኞች፣ የትራንዛክሽን ማረጋገጫ እና አውቶማቲክ የፓኬጅ መክፈቻ
--
-- Key Rules Enforced:
-- - Registration (`register_student_strict`) holds NO active session (session_token/active_session_token/device_id stay NULL).
-- - Login (`login_student_strict`) verifies phone + password and creates an exclusive single-device session lock.
-- - Logout (`logout_student_strict`) clears the remote active session & device lock completely.
-- - No hardcoded/sample price plan data is seeded.
-- ==============================================================================

-- 1. DROP ALL LEGACY / DUPLICATE TABLES & VIEWS (ወደ 6 ሠንጠረዦች ለመጠቅለል)
DROP VIEW IF EXISTS public.quizzes CASCADE;
DROP TABLE IF EXISTS public.worksheets CASCADE;
DROP TABLE IF EXISTS public.activation_codes CASCADE;
DROP TABLE IF EXISTS public.packages CASCADE;
DROP TABLE IF EXISTS public.subscriptions CASCADE;
DROP TABLE IF EXISTS public.video_favorites CASCADE;
DROP TABLE IF EXISTS public.videos CASCADE;
DROP TABLE IF EXISTS public.short_notes CASCADE;
DROP TABLE IF EXISTS public.app_tutorials CASCADE;
DROP TABLE IF EXISTS public.price_plans CASCADE;
DROP TABLE IF EXISTS public.app_announcements CASCADE;
DROP TABLE IF EXISTS public.practice_questions CASCADE;
DROP TABLE IF EXISTS public.exam_questions CASCADE;
DROP TABLE IF EXISTS public.download_analytics CASCADE;
DROP TABLE IF EXISTS public.question_reports CASCADE;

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

-- Helper: Canonical Package ID Normalizer (One Package = One Canonical Name)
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
-- TABLE 1/6: students (Accounts, Auth, Sessions, Subscriptions & Favorites)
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

    -- Subscriptions & Expiration
    subscription_status TEXT NOT NULL DEFAULT 'free' CHECK (subscription_status IN ('free', 'active', 'expired', 'trial')),
    subscription_activated_at TIMESTAMPTZ,
    subscription_expires_at TIMESTAMPTZ,
    subscription_duration_days INTEGER DEFAULT 365,
    activation_code TEXT,
    unlocked_packages TEXT[] NOT NULL DEFAULT '{}',
    favorite_video_ids TEXT[] NOT NULL DEFAULT '{}',
    last_package_update TIMESTAMPTZ,

    is_active BOOLEAN NOT NULL DEFAULT true,
    is_admin BOOLEAN NOT NULL DEFAULT false,
    last_login_at TIMESTAMPTZ,
    last_active_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    CONSTRAINT uq_students_phone_number UNIQUE (phone_number)
);

ALTER TABLE public.students
    ADD COLUMN IF NOT EXISTS active_session_token TEXT,
    ADD COLUMN IF NOT EXISTS device_id TEXT,
    ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS favorite_video_ids TEXT[] NOT NULL DEFAULT '{}';

CREATE INDEX IF NOT EXISTS idx_students_phone ON public.students (phone_number);
CREATE UNIQUE INDEX IF NOT EXISTS idx_students_normalized_phone_unique
    ON public.students (public.normalize_ethiopian_phone(phone_number));
CREATE INDEX IF NOT EXISTS idx_students_session_token ON public.students (session_token);
CREATE INDEX IF NOT EXISTS idx_students_active_session ON public.students (phone_number, active_session_token, device_id);
CREATE INDEX IF NOT EXISTS idx_students_grade ON public.students (grade);
CREATE INDEX IF NOT EXISTS idx_students_sub_status ON public.students (subscription_status);
CREATE INDEX IF NOT EXISTS idx_students_expires ON public.students (subscription_expires_at);

-- ==============================================================================
-- TABLE 2/6: learning_materials
-- (Consolidates: videos, short_notes, app_tutorials, price_plans, app_announcements)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.learning_materials (
    id TEXT PRIMARY KEY,
    material_type TEXT NOT NULL DEFAULT 'video' CHECK (
        material_type IN (
            'video',
            'short_note',
            'how_to_start',
            'motivation',
            'app_tutorial',
            'price_plan',
            'announcement'
        )
    ),
    package_id TEXT UNIQUE,
    grade INTEGER CHECK (grade IS NULL OR grade IN (0, 9, 10, 11, 12)),
    target_grade INTEGER CHECK (target_grade IS NULL OR target_grade IN (9, 10, 11, 12)),
    subject TEXT DEFAULT 'General',
    unit_number INTEGER DEFAULT 1,
    part_number INTEGER DEFAULT 1,
    title TEXT NOT NULL,
    description TEXT,
    summary TEXT,
    category TEXT DEFAULT 'general',
    cover_image_url TEXT,
    thumbnail_url TEXT,
    video_url TEXT,
    play_link TEXT,
    download_url TEXT,
    youtube_video_id TEXT,
    storage_path TEXT,
    pdf_url TEXT,
    page_count INTEGER DEFAULT 1,
    file_size_mb NUMERIC(5, 2) DEFAULT 1.5,
    duration_text TEXT DEFAULT '15 mins',
    price_etb NUMERIC(10, 2) DEFAULT 0.0,
    html_content TEXT,
    price_plan_html TEXT,
    bank_account_info TEXT,
    telegram_admin_url TEXT DEFAULT '',
    link_url TEXT,
    link_label TEXT,
    order_index INTEGER NOT NULL DEFAULT 1,
    is_downloadable BOOLEAN NOT NULL DEFAULT true,
    is_free BOOLEAN NOT NULL DEFAULT false,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_learning_materials_type ON public.learning_materials (material_type, is_active, order_index);
CREATE INDEX IF NOT EXISTS idx_learning_materials_grade_subj ON public.learning_materials (material_type, grade, subject, unit_number, part_number);
CREATE INDEX IF NOT EXISTS idx_learning_materials_price_plan ON public.learning_materials (material_type, is_active, grade, updated_at DESC);

-- ==============================================================================
-- TABLE 3/6: questions
-- (Consolidates: practice_questions, exam_questions)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.questions (
    id TEXT PRIMARY KEY,
    question_mode TEXT NOT NULL DEFAULT 'practice' CHECK (question_mode IN ('practice', 'exam')),
    grade INTEGER NOT NULL DEFAULT 12 CHECK (grade IN (9, 10, 11, 12)),
    stream TEXT DEFAULT 'General',
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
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
    exam_category TEXT DEFAULT 'entrance_12',
    topic TEXT,
    difficulty TEXT DEFAULT 'medium',
    time_limit_seconds INTEGER DEFAULT 60,
    is_free BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_questions_practice_lookup
    ON public.questions (question_mode, grade, subject, unit_number, question_type);
CREATE INDEX IF NOT EXISTS idx_questions_exam_lookup
    ON public.questions (question_mode, grade, subject, stream, order_index, question_number);

-- ==============================================================================
-- TABLE 4/6: student_learning_progress
-- (Consolidates: student_learning_progress, download_analytics)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.student_learning_progress (
    id TEXT PRIMARY KEY,
    record_type TEXT NOT NULL DEFAULT 'subject_progress' CHECK (record_type IN ('subject_progress', 'download_event')),
    student_phone TEXT NOT NULL,
    student_name TEXT DEFAULT 'Student',
    grade INTEGER NOT NULL DEFAULT 12 CHECK (grade IN (0, 9, 10, 11, 12)),
    subject TEXT NOT NULL DEFAULT 'General',
    unit_number INTEGER DEFAULT 1,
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
    -- Download analytics fields (used when record_type = 'download_event')
    content_type TEXT CHECK (content_type IS NULL OR content_type IN ('pdf_note', 'practice_questions', 'exam_mode', 'video')),
    item_title TEXT,
    question_count INTEGER DEFAULT 0,
    downloaded_at TIMESTAMPTZ,
    last_activity_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_progress_type_student ON public.student_learning_progress (record_type, student_phone);
CREATE INDEX IF NOT EXISTS idx_progress_grade ON public.student_learning_progress (record_type, grade, subject);
CREATE INDEX IF NOT EXISTS idx_progress_mastery ON public.student_learning_progress (record_type, composite_mastery);
CREATE INDEX IF NOT EXISTS idx_progress_exam_12_leaderboard ON public.student_learning_progress (record_type, grade, subject, exam_12_score DESC, exam_12_time_seconds ASC);
CREATE INDEX IF NOT EXISTS idx_progress_download_type ON public.student_learning_progress (record_type, content_type, downloaded_at DESC);

-- ==============================================================================
-- TABLE 5/6: feedback_reports
-- (Consolidates: feedback_reports, question_reports)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.feedback_reports (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL DEFAULT 'report' CHECK (type IN ('feedback', 'report', 'question_report')),
    category TEXT NOT NULL DEFAULT 'General',
    rating INTEGER DEFAULT 5,
    grade TEXT DEFAULT 'All Grades',
    subject TEXT DEFAULT 'General',
    unit_number INTEGER DEFAULT 1,
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    author_name TEXT DEFAULT 'Student',
    author_phone TEXT DEFAULT '',
    urgency TEXT DEFAULT 'normal' CHECK (urgency IN ('minor', 'normal', 'high', 'critical')),
    status TEXT DEFAULT 'under_review' CHECK (
        status IN (
            'pending',
            'received',
            'under_review',
            'investigating',
            'reviewed',
            'resolved',
            'dismissed',
            'closed'
        )
    ),
    admin_notes TEXT DEFAULT '',
    -- Question error report fields (used when type = 'question_report')
    question_id TEXT,
    stream TEXT,
    question_number INTEGER,
    question_excerpt TEXT,
    report_reason TEXT,
    resolved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_feedback_type ON public.feedback_reports (type);
CREATE INDEX IF NOT EXISTS idx_feedback_status ON public.feedback_reports (status);
CREATE INDEX IF NOT EXISTS idx_feedback_subject ON public.feedback_reports (subject);
CREATE INDEX IF NOT EXISTS idx_feedback_grade ON public.feedback_reports (grade);
CREATE INDEX IF NOT EXISTS idx_feedback_phone ON public.feedback_reports (author_phone);
CREATE INDEX IF NOT EXISTS idx_feedback_question ON public.feedback_reports (question_id);

-- ==============================================================================
-- TABLE 6/6: payment_submissions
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
-- SECURE DATABASE FUNCTIONS & RPCs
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

-- Registers a new student strictly once per phone number WITHOUT creating or holding any session.
-- The student must explicitly sign in via `login_student_strict` afterwards.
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
            favorite_video_ids,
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
            '{}'::TEXT[],
            true,
            NULL,
            NULL,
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
        'requires_login', true,
        'phone_number', v_norm_phone,
        'full_name', v_clean_name,
        'grade', v_grade,
        'stream', v_stream,
        'unlocked_packages', '[]'::jsonb,
        'subscription_status', 'free'
    );
END;
$$;

-- Server-side login enforcing strict single-device lock (blocks Device B until Device A logs out)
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
        'favorite_video_ids', to_jsonb(COALESCE(v_rec.favorite_video_ids, '{}'::TEXT[])),
        'subscription_status', v_rec.subscription_status,
        'subscription_activated_at', v_rec.subscription_activated_at,
        'subscription_expires_at', v_rec.subscription_expires_at,
        'last_package_update', v_rec.last_package_update,
        'is_active', v_rec.is_active,
        'is_admin', COALESCE(v_rec.is_admin, false)
    );
END;
$$;

-- Server-side explicit logout: clears session lock cleanly when requested by active token or active device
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
        'favorite_video_ids', to_jsonb(COALESCE(v_rec.favorite_video_ids, '{}'::TEXT[])),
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
GRANT EXECUTE ON FUNCTION public.login_student_strict(TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.logout_student_strict(TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.validate_student_session(TEXT, TEXT, TEXT) TO anon, authenticated;

-- Payment Submission Helpers & Approval Trigger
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

-- 1. students: strictly lock direct client access; all auth & sessions run via SECURITY DEFINER RPCs
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Students Block Direct Select" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Insert" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Update" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Delete" ON public.students;
CREATE POLICY "Students Block Direct Select" ON public.students FOR SELECT USING (false);
CREATE POLICY "Students Block Direct Insert" ON public.students FOR INSERT WITH CHECK (false);
CREATE POLICY "Students Block Direct Update" ON public.students FOR UPDATE USING (false) WITH CHECK (false);
CREATE POLICY "Students Block Direct Delete" ON public.students FOR DELETE USING (false);

-- 2. learning_materials: public read on active records
ALTER TABLE public.learning_materials ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public Read Active Learning Materials" ON public.learning_materials;
CREATE POLICY "Public Read Active Learning Materials"
    ON public.learning_materials FOR SELECT USING (is_active = true);

-- 3. questions: public read
ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Public Read Questions" ON public.questions;
CREATE POLICY "Public Read Questions"
    ON public.questions FOR SELECT USING (true);

-- 4. student_learning_progress
ALTER TABLE public.student_learning_progress ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow Public Insert Progress" ON public.student_learning_progress;
DROP POLICY IF EXISTS "Allow Public Select Progress" ON public.student_learning_progress;
DROP POLICY IF EXISTS "Allow Public Update Progress" ON public.student_learning_progress;
CREATE POLICY "Allow Public Insert Progress" ON public.student_learning_progress FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow Public Select Progress" ON public.student_learning_progress FOR SELECT USING (true);
CREATE POLICY "Allow Public Update Progress" ON public.student_learning_progress FOR UPDATE USING (true) WITH CHECK (true);

-- 5. feedback_reports
ALTER TABLE public.feedback_reports ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow Public Insert Reports" ON public.feedback_reports;
DROP POLICY IF EXISTS "Allow Public Select Reports" ON public.feedback_reports;
DROP POLICY IF EXISTS "Allow Public Update Reports" ON public.feedback_reports;
CREATE POLICY "Allow Public Insert Reports" ON public.feedback_reports FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow Public Select Reports" ON public.feedback_reports FOR SELECT USING (true);
CREATE POLICY "Allow Public Update Reports" ON public.feedback_reports FOR UPDATE USING (true) WITH CHECK (true);

-- 6. payment_submissions
ALTER TABLE public.payment_submissions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Allow public select for payment_submissions" ON public.payment_submissions;
DROP POLICY IF EXISTS "Allow public insert for payment_submissions" ON public.payment_submissions;
DROP POLICY IF EXISTS "Allow public update for payment_submissions" ON public.payment_submissions;
CREATE POLICY "Allow public select for payment_submissions" ON public.payment_submissions FOR SELECT USING (true);
CREATE POLICY "Allow public insert for payment_submissions" ON public.payment_submissions FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow public update for payment_submissions" ON public.payment_submissions FOR UPDATE USING (true);

-- ==============================================================================
-- VERIFICATION: Confirm exactly 6 base tables exist in public schema
-- ==============================================================================
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
ORDER BY table_name;
