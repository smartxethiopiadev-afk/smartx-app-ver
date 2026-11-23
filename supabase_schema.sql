-- ==============================================================================
-- ETHIO CONCEPT CENTER (ኢትዮ ፅንሰ ሀሳብ ማዕከል)
-- STREAMLINED PRODUCTION SUPABASE / POSTGRESQL DATABASE SCHEMA
-- 
-- የተስተካከለ እና የተጠቃለለ ስኪማ፦
-- 1. አላስፈላጊ የነበሩት ሠንጠረዦች (activation_codes, packages, subscriptions, worksheets) ተሰርዘዋል።
-- 2. ሁሉም የደንበኝነት ምዝገባ፣ የፓኬጅ ፈቃድ፣ የማግበሪያ ኮድ፣ እና የጊዜ ቆጠራ በቀጥታ በ 'students' ሠንጠረዥ ላይ ተጠቃሏል።
-- 3. የጊዜ ቆጠራ (Expiration) ንቁ ከሆነበት ሰዓት (subscription_activated_at) ጀምሮ ይቆጥራል
--    (ከ 5 ደቂቃ እስከ 3 ዓመታት ድረስ መቆየት የሚችል)፤ ከመስመር ውጭም (Offline) ይሰራል!
-- 4. Single-Device Session Security: Strict single-device lock (blocks Device B until Device A logs out).
-- ==============================================================================

-- 1. DROP UNWANTED TABLES (በተጠቃሚው ትዕዛዝ መሰረት የተሰረዙ ሠንጠረዦች)
DROP TABLE IF EXISTS public.worksheets CASCADE;
DROP TABLE IF EXISTS public.activation_codes CASCADE;
DROP TABLE IF EXISTS public.packages CASCADE;
DROP TABLE IF EXISTS public.subscriptions CASCADE;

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
-- 1. TABLE: students (ሁሉም መረጃዎች በአንድ ላይ የተጠቃለሉበት ዋና ሠንጠረዥ)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.students (
    phone_number TEXT PRIMARY KEY,                       -- e.g. '0911223344'
    full_name TEXT NOT NULL,                             -- የተማሪው ሙሉ ስም
    grade INTEGER NOT NULL DEFAULT 9 CHECK (grade IN (9, 10, 11, 12)),
    stream TEXT DEFAULT 'General' CHECK (stream IN ('Natural', 'Social', 'General')),
    password_hash TEXT,                                  -- SHA-256 + Salted Password Hash
    password_salt TEXT,                                  -- Random Cryptographic Salt
    session_token TEXT,                                  -- Legacy/Synced UUID v4 token
    active_session_token TEXT,                           -- Strict Active Single-Device Session Token
    device_id TEXT,                                      -- Persistent Device Identifier bound while logged in
    
    -- የደንበኝነት ምዝገባ እና የጊዜ ቆጣሪ (Subscription & Expiration System)
    subscription_status TEXT NOT NULL DEFAULT 'free' CHECK (subscription_status IN ('free', 'active', 'expired', 'trial')),
    subscription_activated_at TIMESTAMPTZ,              -- አክቲቭ የሆነበት ትክክለኛ ሰዓት (ቆጠራው የሚጀምረው ከዚህ ነው)
    subscription_expires_at TIMESTAMPTZ,                -- የሚያበቃበት ትክክለኛ ሰዓት (ከ 5 ደቂቃ እስከ 3 ዓመታት)
    subscription_duration_days INTEGER DEFAULT 365,      -- የቆይታ ቀናት ብዛት
    activation_code TEXT,                                -- ለተማሪው የተሰጠ ወይም የተጠቀመበት የማግበሪያ ኮድ
    unlocked_packages TEXT[] NOT NULL DEFAULT '{}',      -- የተከፈቱ ጥቅሎች (e.g. {'pkg_grade_12', 'pkg_all_grades'})
    last_package_update TIMESTAMPTZ,
    
    is_active BOOLEAN NOT NULL DEFAULT true,             -- አካውንቱ እንዳይዘጋ
    is_admin BOOLEAN NOT NULL DEFAULT false,             -- የአድሚን መቆጣጠሪያ ፈቃድ
    last_login_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    last_active_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    CONSTRAINT uq_students_phone_number UNIQUE (phone_number)
);

-- Safe migrations for existing deployments
ALTER TABLE public.students
    ADD COLUMN IF NOT EXISTS active_session_token TEXT,
    ADD COLUMN IF NOT EXISTS device_id TEXT,
    ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT false;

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
-- 2. TABLE: videos (የትምህርት ቪዲዮዎች)
-- ==============================================================================
-- * Unit 1 = 100% ነፃ (Trial)
-- * Unit 2+ = የተቆለፈ (ጥቅል ይፈልጋል)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.videos (
    id TEXT PRIMARY KEY,                                 -- e.g. 'g12_math_u1_p1'
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,                               -- e.g. 'Mathematics', 'Physics', 'Chemistry'
    unit_number INTEGER NOT NULL DEFAULT 1,
    part_number INTEGER NOT NULL DEFAULT 1,              -- ክፍል 1, ክፍል 2, ክፍል 3...
    title TEXT NOT NULL,
    description TEXT,
    cover_image_url TEXT,                                -- 16:9 Banner Image URL
    video_url TEXT NOT NULL,                             -- MP4 Streaming or YouTube URL
    download_url TEXT,                                   -- Optional direct Supabase/Google Drive download URL
    youtube_video_id TEXT,                               -- Optional YouTube Video ID (11 chars)
    storage_path TEXT,
    thumbnail_url TEXT,
    duration_text TEXT NOT NULL DEFAULT '18 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_downloadable BOOLEAN NOT NULL DEFAULT true,
    is_free BOOLEAN NOT NULL DEFAULT false,              -- Unit 1 = true, Unit 2+ = false
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.videos
    ADD COLUMN IF NOT EXISTS download_url TEXT,
    ADD COLUMN IF NOT EXISTS youtube_video_id TEXT;

CREATE INDEX IF NOT EXISTS idx_videos_lookup ON public.videos (grade, subject, unit_number, part_number);
CREATE INDEX IF NOT EXISTS idx_videos_order ON public.videos (grade, subject, order_index);

-- ==============================================================================
-- 3. TABLE: short_notes (የማጠቃለያ ፒዲኤፍ ኖቶች)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.short_notes (
    id TEXT PRIMARY KEY,                                 -- e.g. 'g12_math_u1_note'
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
    title TEXT NOT NULL,
    pdf_url TEXT NOT NULL,                               -- የፒዲኤፍ ፋይል መገኛ
    storage_path TEXT,
    page_count INTEGER DEFAULT 1,
    file_size_mb NUMERIC(5, 2) DEFAULT 1.5,
    summary TEXT,
    is_free BOOLEAN NOT NULL DEFAULT false,              -- Unit 1 = true, Unit 2+ = false
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_short_notes_lookup ON public.short_notes (grade, subject, unit_number);

-- ==============================================================================
-- 4. TABLE: practice_questions (የልምምድ ፈተና ጥያቄዎች እና ማብራሪያዎች)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.practice_questions (
    id TEXT PRIMARY KEY,                                 -- e.g. 'pq_g12_math_u1_01'
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
    question_number INTEGER NOT NULL DEFAULT 1,
    question_type TEXT NOT NULL DEFAULT 'multipleChoice' CHECK (question_type IN ('multipleChoice', 'trueFalse', 'blankSpace', 'matching')),
    question_text TEXT NOT NULL,
    question_html TEXT,
    options JSONB NOT NULL DEFAULT '[]'::jsonb,          -- [{"text": "...", "is_correct": true, "key": "A"}]
    matching_pairs JSONB,
    correct_answer TEXT,
    explanation TEXT,
    explanation_html TEXT,
    difficulty TEXT DEFAULT 'medium' CHECK (difficulty IN ('easy', 'medium', 'hard')),
    is_free BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_practice_questions_lookup ON public.practice_questions (grade, subject, unit_number, question_type);

-- Backward compatibility view if older client code references 'quizzes'
CREATE OR REPLACE VIEW public.quizzes AS 
SELECT 
    id, grade, subject, unit_number, question_text, options, 
    0 as correct_option_index, explanation, difficulty, is_free, created_at 
FROM public.practice_questions;

-- ==============================================================================
-- 5. TABLE: app_tutorials (የመተግበሪያ አጠቃቀም፣ ተነሳሽነት፣ የዋጋ ሰንጠረዥ እና ባንክ)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.app_tutorials (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    video_type TEXT NOT NULL CHECK (video_type IN ('how_to_start', 'motivation', 'app_tutorial')),
    cover_image_url TEXT,
    video_url TEXT,
    download_url TEXT,
    youtube_video_id TEXT,
    storage_path TEXT,
    thumbnail_url TEXT,
    price_plan_html TEXT,                                -- Responsive HTML የዋጋ ሰንጠረዥ
    bank_account_info TEXT,                              -- የባንክ ሂሳብ ቁጥሮች
    telegram_admin_url TEXT DEFAULT 'https://t.me/smart_x_help',
    duration_text TEXT NOT NULL DEFAULT '5 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.app_tutorials
    ADD COLUMN IF NOT EXISTS download_url TEXT,
    ADD COLUMN IF NOT EXISTS youtube_video_id TEXT,
    ADD COLUMN IF NOT EXISTS storage_path TEXT;

CREATE INDEX IF NOT EXISTS idx_app_tutorials_type ON public.app_tutorials (video_type, order_index);

-- ==============================================================================
-- 6. TABLE: video_favorites (የተማሪዎች ተወዳጅ ቪዲዮዎች)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.video_favorites (
    user_phone TEXT NOT NULL REFERENCES public.students(phone_number) ON DELETE CASCADE,
    video_id TEXT NOT NULL REFERENCES public.videos(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    PRIMARY KEY (user_phone, video_id)
);

-- ==============================================================================
-- 7. SECURE DATABASE PROCEDURE: activate_student_package
-- ==============================================================================
-- ይህ ፈንክሽን የጥቅል ማግበርን በ 'students' ሠንጠረዥ ላይ በቀጥታ ያከናውናል፦
-- 1. የቆይታ ቀናቱን (duration_days ወይም duration_minutes) ይቀበላል (ከ 5 ደቂቃ እስከ 3 ዓመታት)።
-- 2. ቆጠራውን አክቲቭ ከተደረገበት ሰዓት (now()) ጀምሮ ያሰላል።
-- 3. ፓኬጆችን ወደ unlocked_packages ይጨምራል።
-- 4. activation_code ይመዘግባል።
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
AS $$
DECLARE
    v_clean_phone TEXT;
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

    -- 1. Expiration Calculation
    -- Calculate target expiration from this activation
    IF p_duration_minutes IS NOT NULL AND p_duration_minutes > 0 THEN
        v_new_expires_at := v_activated_at + (p_duration_minutes || ' minutes')::INTERVAL;
    ELSE
        v_new_expires_at := v_activated_at + (COALESCE(p_duration_days, 365) || ' days')::INTERVAL;
    END IF;

    -- Non-regressive Expiration: extend or preserve so adding a new package never prematurely expires active subjects
    IF v_student_rec.subscription_expires_at IS NOT NULL AND v_student_rec.subscription_expires_at > v_new_expires_at THEN
        v_expires_at := v_student_rec.subscription_expires_at;
    ELSE
        v_expires_at := v_new_expires_at;
    END IF;

    -- 2. Dynamic Package Array Append without duplicates:
    v_packages := COALESCE(v_student_rec.unlocked_packages, '{}'::TEXT[]);
    IF p_package_id IS NOT NULL AND trim(p_package_id) <> '' AND NOT (p_package_id = ANY(v_packages)) THEN
        v_packages := array_append(v_packages, p_package_id);
    END IF;

    -- 3. Update students table atomically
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
        'package_id', p_package_id,
        'unlocked_packages', v_packages,
        'activated_at', COALESCE(v_student_rec.subscription_activated_at, v_activated_at),
        'expires_at', v_expires_at
    );
END;
$$;

-- Helper RPC for code redemption with package append and expiration preservation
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
BEGIN
    -- Determine default package by code prefix or fallback
    IF lower(p_code) LIKE '%all%' OR lower(p_code) LIKE '%vip%' THEN
        v_pkg := 'pkg_all_grades';
    ELSIF lower(p_code) LIKE '%g12_math%' THEN
        v_pkg := 'pkg_g12_mathematics';
    ELSIF lower(p_code) LIKE '%g9_phys%' THEN
        v_pkg := 'pkg_g9_physics';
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
-- 7B. SERVER-SIDE AUTHENTICATION & STRICT SINGLE-DEVICE SESSION LOCK RPCs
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

-- Checks whether a normalized phone number is already registered without exposing PII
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

-- Registers a new student strictly once per phone number (rejects duplicates at DB level)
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

    -- Enforce strict uniqueness before insert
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

-- Server-side login enforcing strict single-device lock (blocks Device B until Device A explicitly logs out)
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

    -- Verify password hash server-side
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
        -- Legacy account migration: bind password on first login
        v_new_salt := encode(gen_random_bytes(16), 'hex');
        UPDATE public.students
        SET password_salt = v_new_salt,
            password_hash = public.hash_student_password(v_clean_pass, v_new_salt)
        WHERE phone_number = v_rec.phone_number;
    END IF;

    -- STRICT SINGLE-DEVICE SESSION LOCK:
    -- Block Device B whenever active_session_token is active on another device_id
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

    -- Issue fresh session lock to this verified device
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

-- Server-side explicit logout: only the active device/token owner can release the session lock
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

-- Server-side continuous session & subscription check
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
GRANT EXECUTE ON FUNCTION public.login_student_strict(TEXT, TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.logout_student_strict(TEXT, TEXT, TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.validate_student_session(TEXT, TEXT, TEXT) TO anon, authenticated;

-- ==============================================================================
-- 8. ROW LEVEL SECURITY (RLS) POLICIES
-- ==============================================================================
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.short_notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.practice_questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_tutorials ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.video_favorites ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public Read Videos" ON public.videos;
CREATE POLICY "Public Read Videos" ON public.videos FOR SELECT USING (true);
DROP POLICY IF EXISTS "Public Read Short Notes" ON public.short_notes;
CREATE POLICY "Public Read Short Notes" ON public.short_notes FOR SELECT USING (true);
DROP POLICY IF EXISTS "Public Read Practice Questions" ON public.practice_questions;
CREATE POLICY "Public Read Practice Questions" ON public.practice_questions FOR SELECT USING (true);
DROP POLICY IF EXISTS "Public Read App Tutorials" ON public.app_tutorials;
CREATE POLICY "Public Read App Tutorials" ON public.app_tutorials FOR SELECT USING (is_active = true);

-- Hardened Student Policies:
-- Direct anonymous INSERT / UPDATE / DELETE / SELECT on public.students are blocked
-- so credentials, active_session_token, and device_id locks cannot be bypassed client-side.
-- All auth, session validation, and logout calls execute exclusively via SECURITY DEFINER RPCs.
DROP POLICY IF EXISTS "Student Read Own Profile" ON public.students;
DROP POLICY IF EXISTS "Student Registration Insert" ON public.students;
DROP POLICY IF EXISTS "Student Session Update" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Select" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Insert" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Update" ON public.students;
DROP POLICY IF EXISTS "Students Block Direct Delete" ON public.students;

CREATE POLICY "Students Block Direct Select" ON public.students FOR SELECT USING (false);
CREATE POLICY "Students Block Direct Insert" ON public.students FOR INSERT WITH CHECK (false);
CREATE POLICY "Students Block Direct Update" ON public.students FOR UPDATE USING (false) WITH CHECK (false);
CREATE POLICY "Students Block Direct Delete" ON public.students FOR DELETE USING (false);

-- Favorites Policy
DROP POLICY IF EXISTS "Favorites Access" ON public.video_favorites;
CREATE POLICY "Favorites Access" ON public.video_favorites FOR ALL USING (true) WITH CHECK (true);

-- ==============================================================================
-- 9. SAMPLE SEED DATA
-- ==============================================================================

-- A. SAMPLE APP TUTORIALS & HTML PRICING TABLE
INSERT INTO public.app_tutorials (
    id, title, video_type, video_url, thumbnail_url, duration_text, order_index, is_active,
    price_plan_html, bank_account_info, telegram_admin_url
) VALUES (
    'tut_how_to_start_01',
    'እንዴት እንደሚጀመር - የመተግበሪያው አጠቃቀም ሙሉ መመሪያ (How to Start)',
    'how_to_start',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?w=800&auto=format&fit=crop&q=80',
    '4 mins',
    1,
    true,
    '<!DOCTYPE html><html><head><meta charset="utf-8"><style>* { box-sizing: border-box; margin: 0; padding: 0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; } body { background: #0F172A; color: #F8FAFC; padding: 16px; line-height: 1.5; } .header-banner { background: linear-gradient(135deg, #0284C7, #0369A1); padding: 18px; border-radius: 16px; text-align: center; margin-bottom: 20px; } .header-banner h1 { font-size: 20px; font-weight: 800; color: #fff; margin-bottom: 4px; } .card-grid { display: grid; grid-template-columns: 1fr; gap: 14px; margin-bottom: 22px; } .plan-card { background: #1E293B; border: 1.5px solid #334155; border-radius: 16px; padding: 18px; position: relative; } .plan-card.featured { border-color: #10B981; background: linear-gradient(180deg, #132E27 0%, #1E293B 100%); } .badge { position: absolute; top: -11px; right: 16px; background: #10B981; color: #fff; font-size: 11px; font-weight: 800; padding: 3px 10px; border-radius: 12px; } .plan-name { font-size: 17px; font-weight: 800; color: #fff; margin-bottom: 6px; } .price { font-size: 24px; font-weight: 900; color: #38BDF8; margin-bottom: 12px; } .bank-section { background: #1E293B; border: 1px solid #334155; border-radius: 16px; padding: 18px; margin-bottom: 18px; } .bank-row { background: #0F172A; border: 1px solid #334155; border-radius: 12px; padding: 12px; margin-bottom: 10px; } .bank-acc { font-size: 15px; font-weight: 900; color: #38BDF8; margin-top: 3px; }</style></head><body><div class="header-banner"><h1>Ethio Concept Center • የክፍያ እቅዶች</h1><p>የማትሪክ እና የከፍተኛ ውጤት ማረጋገጫ የትምህርት ጥቅሎች</p></div><div class="card-grid"><div class="plan-card"><div class="plan-name">1. የቪዲዮ ትምህርት ጥቅል (Video Only)</div><div class="price">299 ETB <span>/ አመት</span></div></div><div class="plan-card featured"><div class="badge">🔥 COMPLETE VIP</div><div class="plan-name">2. ሙሉ የትምህርት ጥቅል (Complete VIP)</div><div class="price">499 ETB <span>/ አመት</span></div></div></div><div class="bank-section"><div class="bank-row"><div>የኢትዮጵያ ንግድ ባንክ (CBE)</div><div class="bank-acc">1000297614234</div><div>ስም፡ Habtamu Yifiru</div></div><div class="bank-row"><div>ቴሌብር (Telebirr)</div><div class="bank-acc">0900297614</div><div>ስም፡ Habtamu Yifiru</div></div></div></body></html>',
    'CBE Bank: 1000297614234 (Habtamu Yifiru)\nTelebirr: 0900297614 (Habtamu Yifiru)\nAwash Bank: 01425112345600 (Habtamu Yifiru)',
    'https://t.me/smart_x_help'
) ON CONFLICT (id) DO UPDATE SET title = EXCLUDED.title;

-- B. SAMPLE CURRICULUM VIDEOS (Unit 1 Free, Unit 2 Locked)
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, cover_image_url, video_url, thumbnail_url, duration_text, order_index, is_free)
VALUES
(
    'g12_math_u1_p1', 12, 'Mathematics', 1, 1,
    'Unit 1: Sequences and Series - Part 1 (Arithmetic Progressions)',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    '22 mins', 1, true -- 100% ነፃ መመልከቻ
),
(
    'g12_math_u1_p2', 12, 'Mathematics', 1, 2,
    'Unit 1: Sequences and Series - Part 2 (Geometric Progressions)',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    '25 mins', 2, true
),
(
    'g12_math_u2_p1', 12, 'Mathematics', 2, 1,
    'Unit 2: Introduction to Calculus - Part 1 (Limits & Continuity)',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=800&auto=format&fit=crop&q=80',
    '26 mins', 1, false -- የተቆለፈ (ጥቅል ያስፈልገዋል)
)
ON CONFLICT (id) DO UPDATE SET title = EXCLUDED.title, is_free = EXCLUDED.is_free;

-- C. SAMPLE SHORT NOTES (PDFs)
INSERT INTO public.short_notes (id, grade, subject, unit_number, title, pdf_url, page_count, summary, is_free)
VALUES
(
    'g12_math_u1_note', 12, 'Mathematics', 1,
    'Unit 1: Sequences & Series - High Yield Summary',
    'https://raw.githubusercontent.com/mozilla/pdf.js/ba2edeae/web/compressed.tracemonkey-pldi-09.pdf',
    14, 'የአሪቲሜቲክ እና የጂኦሜትሪክ ቅደም ተከተሎች አጠቃላይ ማጠቃለያ ቀመሮች እና አጫጭር መንገዶች።',
    true
),
(
    'g12_math_u2_note', 12, 'Mathematics', 2,
    'Unit 2: Introduction to Calculus - High Yield Summary',
    'https://raw.githubusercontent.com/mozilla/pdf.js/ba2edeae/web/compressed.tracemonkey-pldi-09.pdf',
    18, 'የሊሚትስ እና የኮንቲኒዩቲ መሰረታዊ ቀመሮችና የማትሪክ ፈተና ቁልፍ ነጥቦች።',
    false -- የተቆለፈ
)
ON CONFLICT (id) DO UPDATE SET title = EXCLUDED.title, is_free = EXCLUDED.is_free;

-- D. SAMPLE PRACTICE QUESTIONS
INSERT INTO public.practice_questions (id, grade, subject, unit_number, question_number, question_type, question_text, options, correct_answer, explanation, difficulty, is_free)
VALUES
(
    'pq_g12_math_u1_01', 12, 'Mathematics', 1, 1, 'multipleChoice',
    'What is the common difference (d) of the arithmetic progression: 5, 11, 17, 23, ...?',
    '[{"key": "A", "text": "4", "is_correct": false}, {"key": "B", "text": "6", "is_correct": true}, {"key": "C", "text": "5", "is_correct": false}, {"key": "D", "text": "7", "is_correct": false}]'::jsonb,
    'B', 'The common difference d = 11 - 5 = 6.', 'easy', true
)
ON CONFLICT (id) DO UPDATE SET question_text = EXCLUDED.question_text, is_free = EXCLUDED.is_free;

-- ==============================================================================
-- 10. TABLE: feedback_reports (የችግር ሪፖርቶች እና የተማሪዎች አስተያየት ሰንጠረዥ)
-- ==============================================================================
-- Allows students to report quiz errors, typos, and video issues, and allows
-- the database owner/admin to track, review, and resolve tickets.
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.feedback_reports (
    id TEXT PRIMARY KEY,                                 -- e.g. '#ECC-7429'
    type TEXT NOT NULL DEFAULT 'report' CHECK (type IN ('feedback', 'report')),
    category TEXT NOT NULL,                              -- 'Wrong Quiz Answer Key', 'Typo in Short Notes', etc.
    rating INTEGER DEFAULT 5,                            -- 1 - 5 stars
    grade TEXT DEFAULT 'All Grades',                     -- 'Grade 9', 'Grade 10', etc.
    subject TEXT DEFAULT 'General',                      -- 'Mathematics', 'Physics', etc.
    unit_number INTEGER DEFAULT 1,
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    author_name TEXT DEFAULT 'Student',
    author_phone TEXT DEFAULT '',
    urgency TEXT DEFAULT 'normal' CHECK (urgency IN ('minor', 'normal', 'high', 'critical')),
    status TEXT DEFAULT 'under_review' CHECK (status IN ('received', 'under_review', 'investigating', 'resolved', 'closed')),
    admin_notes TEXT DEFAULT '',                         -- Note from owner/admin to student
    resolved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_feedback_type ON public.feedback_reports (type);
CREATE INDEX IF NOT EXISTS idx_feedback_status ON public.feedback_reports (status);
CREATE INDEX IF NOT EXISTS idx_feedback_subject ON public.feedback_reports (subject);
CREATE INDEX IF NOT EXISTS idx_feedback_grade ON public.feedback_reports (grade);
CREATE INDEX IF NOT EXISTS idx_feedback_phone ON public.feedback_reports (author_phone);

ALTER TABLE public.feedback_reports ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Allow Public Insert Reports" ON public.feedback_reports FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow Public Select Reports" ON public.feedback_reports FOR SELECT USING (true);
CREATE POLICY "Allow Public Update Reports" ON public.feedback_reports FOR UPDATE USING (true) WITH CHECK (true);

-- ==============================================================================
-- 11. TABLE: student_learning_progress (የተማሪዎች የትምህርት እድገት ሰንጠረዥ)
-- ==============================================================================
-- Tracks multi-system progress for each student per grade and subject:
-- short notes downloaded, practice accuracy, exams taken, videos watched, and mastery %
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.student_learning_progress (
    id TEXT PRIMARY KEY,                                 -- e.g. '${phone}_g${grade}_${subject}'
    student_phone TEXT NOT NULL,
    student_name TEXT DEFAULT 'Student',
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,
    total_units INTEGER DEFAULT 6,
    notes_downloaded INTEGER DEFAULT 0,
    practice_questions_solved INTEGER DEFAULT 0,
    practice_accuracy INTEGER DEFAULT 0,                 -- 0 - 100%
    exam_attempts INTEGER DEFAULT 0,
    exam_average_score INTEGER DEFAULT 0,                -- 0 - 100%
    exam_12_score INTEGER DEFAULT 0,                     -- Grade 12 Entrance Exam Best Score %
    exam_12_time_seconds INTEGER DEFAULT 0,              -- Time spent in seconds for tie-breaking
    exam_12_correct_count INTEGER DEFAULT 0,
    exam_12_total_questions INTEGER DEFAULT 0,
    exam_12_stream TEXT DEFAULT 'Natural',               -- 'Natural' or 'Social'
    exam_12_updated_at TIMESTAMPTZ,
    videos_watched INTEGER DEFAULT 0,
    videos_downloaded INTEGER DEFAULT 0,
    study_streak_days INTEGER DEFAULT 1,
    composite_mastery INTEGER DEFAULT 0,                 -- 0 - 100%
    mastery_level TEXT DEFAULT 'needs_work',             -- 'mastered', 'advanced', 'in_progress', 'needs_work'
    last_activity_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Safe migration for existing databases
ALTER TABLE public.student_learning_progress
    ADD COLUMN IF NOT EXISTS exam_12_score INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS exam_12_time_seconds INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS exam_12_correct_count INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS exam_12_total_questions INTEGER DEFAULT 0,
    ADD COLUMN IF NOT EXISTS exam_12_stream TEXT DEFAULT 'Natural',
    ADD COLUMN IF NOT EXISTS exam_12_updated_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_progress_student ON public.student_learning_progress (student_phone);
CREATE INDEX IF NOT EXISTS idx_progress_grade ON public.student_learning_progress (grade);
CREATE INDEX IF NOT EXISTS idx_progress_subject ON public.student_learning_progress (subject);
CREATE INDEX IF NOT EXISTS idx_progress_mastery ON public.student_learning_progress (composite_mastery);
CREATE INDEX IF NOT EXISTS idx_progress_exam_12_leaderboard ON public.student_learning_progress (grade, subject, exam_12_score DESC, exam_12_time_seconds ASC);
CREATE INDEX IF NOT EXISTS idx_progress_exam_12_all ON public.student_learning_progress (grade, exam_12_score DESC, exam_12_time_seconds ASC);

ALTER TABLE public.student_learning_progress ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Allow Public Insert Progress" ON public.student_learning_progress FOR INSERT WITH CHECK (true);
CREATE POLICY "Allow Public Select Progress" ON public.student_learning_progress FOR SELECT USING (true);
CREATE POLICY "Allow Public Update Progress" ON public.student_learning_progress FOR UPDATE USING (true) WITH CHECK (true);

-- Sample Seed Data for Reports
INSERT INTO public.feedback_reports (id, type, category, rating, grade, subject, unit_number, title, description, author_name, author_phone, urgency, status, admin_notes)
VALUES
(
    '#ECC-1001', 'report', 'Wrong Quiz Answer Key', 5, 'Grade 12', 'Mathematics', 1,
    'Unit 1 Q5 formula has typo in option B',
    'Question 5 option B had arithmetic sum written as S_n = n/2(a + l) instead of (2a + (n-1)d).',
    'Abebe Kebede', '0911223344', 'high', 'resolved',
    'እናመሰግናለን! የቀመሩ ግድፈት በዳታቤዝ ላይ ተስተካክሏል።'
),
(
    '#ECC-1002', 'feedback', 'Content Quality', 5, 'Grade 11', 'Physics', 2,
    'Great explanation on Newton laws and friction',
    'The practice questions are very aligned with the national matric exam format.',
    'Selamawit D.', '0922334455', 'normal', 'under_review',
    'መልካም አስተያየትዎን ተቀብለናል፤ በቅርቡ ተጨማሪ የሞዴል ፈተናዎች ይለቀቃሉ!'
)
ON CONFLICT (id) DO NOTHING;

-- Sample Seed Data for Student Learning Progress (Supervisor / Admin Monitoring)
INSERT INTO public.student_learning_progress (
    id, student_phone, student_name, grade, subject, total_units, notes_downloaded,
    practice_questions_solved, practice_accuracy, exam_attempts, exam_average_score,
    videos_watched, videos_downloaded, study_streak_days, composite_mastery,
    mastery_level, last_activity_at
)
VALUES
(
    '0911223344_g12_mathematics', '0911223344', 'Abebe Kebede', 12, 'Mathematics', 6, 6,
    60, 94, 4, 91, 6, 4, 14, 93, 'mastered', timezone('utc'::text, now()) - interval '18 minutes'
),
(
    '0922334455_g12_physics', '0922334455', 'Bethlehem Tadesse', 12, 'Physics', 6, 5,
    50, 88, 3, 85, 5, 3, 9, 86, 'mastered', timezone('utc'::text, now()) - interval '2 hours'
),
(
    '0933445566_g12_chemistry', '0933445566', 'Yohannes Mengistu', 12, 'Chemistry', 6, 4,
    40, 81, 2, 78, 4, 2, 6, 77, 'advanced', timezone('utc'::text, now()) - interval '5 hours'
),
(
    '0944556677_g11_biology', '0944556677', 'Sara Haile', 11, 'Biology', 6, 6,
    55, 90, 3, 88, 6, 5, 12, 90, 'mastered', timezone('utc'::text, now()) - interval '45 minutes'
),
(
    '0955667788_g11_english', '0955667788', 'Dawit Kassa', 11, 'English', 6, 3,
    30, 72, 2, 68, 3, 1, 4, 67, 'advanced', timezone('utc'::text, now()) - interval '8 hours'
),
(
    '0966778899_g10_mathematics', '0966778899', 'Almaz Worku', 10, 'Mathematics', 6, 4,
    42, 76, 2, 74, 4, 2, 5, 73, 'advanced', timezone('utc'::text, now()) - interval '1 day'
),
(
    '0977889900_g9_physics', '0977889900', 'Samuel Girma', 9, 'Physics', 6, 2,
    20, 62, 1, 56, 2, 1, 2, 54, 'advanced', timezone('utc'::text, now()) - interval '2 days'
)
ON CONFLICT (id) DO NOTHING;

-- ==============================================================================
-- TABLE: download_analytics (የፒዲኤፍ ማጠቃለያዎች፣ የጥያቄ ልምምድ እና ፈተና ዳውንሎድ መዝገብ)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.download_analytics (
    id TEXT PRIMARY KEY,
    user_phone TEXT NOT NULL,
    student_name TEXT,
    grade INTEGER NOT NULL,
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
    content_type TEXT NOT NULL CHECK (content_type IN ('pdf_note', 'practice_questions', 'exam_mode', 'video')),
    item_title TEXT,
    question_count INTEGER DEFAULT 0,
    downloaded_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_download_analytics_phone ON public.download_analytics (user_phone);
CREATE INDEX IF NOT EXISTS idx_download_analytics_type ON public.download_analytics (content_type);
CREATE INDEX IF NOT EXISTS idx_download_analytics_grade ON public.download_analytics (grade, subject);

ALTER TABLE public.download_analytics ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public read for download_analytics" ON public.download_analytics;
CREATE POLICY "Allow public read for download_analytics"
ON public.download_analytics FOR SELECT USING (true);

DROP POLICY IF EXISTS "Allow insert for download_analytics" ON public.download_analytics;
CREATE POLICY "Allow insert for download_analytics"
ON public.download_analytics FOR INSERT WITH CHECK (true);

-- ==============================================================================
-- TABLE: payment_submissions (የክፍያ ደረሰኝ ስክሪንሾት እና የትራንዛክሽን ማረጋገጫ መዝገብ)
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

ALTER TABLE public.payment_submissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public select for payment_submissions" ON public.payment_submissions;
CREATE POLICY "Allow public select for payment_submissions"
ON public.payment_submissions FOR SELECT USING (true);

DROP POLICY IF EXISTS "Allow public insert for payment_submissions" ON public.payment_submissions;
CREATE POLICY "Allow public insert for payment_submissions"
ON public.payment_submissions FOR INSERT WITH CHECK (true);

DROP POLICY IF EXISTS "Allow public update for payment_submissions" ON public.payment_submissions;
CREATE POLICY "Allow public update for payment_submissions"
ON public.payment_submissions FOR UPDATE USING (true);

-- Helper: Maps a payment submission's package_type & grade to canonical package IDs
CREATE OR REPLACE FUNCTION public.resolve_package_id_from_submission(
    p_package_type TEXT,
    p_grade INTEGER DEFAULT 9
)
RETURNS TEXT
LANGUAGE plpgsql
IMMUTABLE
AS $$
DECLARE
    v_pkg_lower TEXT := lower(COALESCE(p_package_type, ''));
    v_grade INTEGER := CASE WHEN p_grade IN (9, 10, 11, 12) THEN p_grade ELSE 9 END;
BEGIN
    IF v_pkg_lower LIKE '%vip%' OR v_pkg_lower LIKE '%all grades%' OR v_pkg_lower LIKE '%9-12%' THEN
        RETURN 'pkg_all_grades';
    ELSIF v_pkg_lower LIKE '%exam_mode%' OR v_pkg_lower LIKE '%exam mode%' OR v_pkg_lower LIKE '%entrance%' OR v_pkg_lower LIKE '%matric%' THEN
        RETURN 'pkg_exam_' || CASE WHEN p_grade IN (9, 10, 11, 12) THEN p_grade ELSE 12 END;
    ELSE
        RETURN 'pkg_grade_' || v_grade;
    END IF;
END;
$$;

-- Trigger Function: Automatically upgrades public.students whenever a payment_submission is set to 'approved'
-- (Works seamlessly whether approved via RPC OR directly edited in Supabase Table Editor!)
CREATE OR REPLACE FUNCTION public.sync_student_on_payment_approval()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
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

-- 12. STORED PROCEDURE: approve_payment_submission (አድሚኑ በአንድ ክሊክ ክፍያ አረጋግጦ ጥቅል የሚከፍትበት)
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
    v_act_res JSONB;
BEGIN
    SELECT * INTO v_sub FROM public.payment_submissions WHERE id = p_submission_id;
    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'የክፍያ መዝገቡ አልተገኘም።');
    END IF;

    v_pkg := public.resolve_package_id_from_submission(v_sub.package_type, v_sub.grade);

    -- Update submission status to 'approved' (also fires trigger as belt-and-suspenders)
    UPDATE public.payment_submissions
    SET 
        status = 'approved',
        verified_at = timezone('utc'::text, now()),
        admin_notes = COALESCE(NULLIF(trim(p_admin_notes), ''), 'ክፍያዎ ተረጋግጦ ጥቅልዎ በተሳካ ሁኔታ ተከፍቷል!')
    WHERE id = p_submission_id;

    -- Unlock student package atomically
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

-- 13. STORED PROCEDURE: reject_payment_submission (ክፍያ ውድቅ ማድረጊያ ከምክንያት ጋር)
CREATE OR REPLACE FUNCTION public.reject_payment_submission(
    p_submission_id TEXT,
    p_reason TEXT DEFAULT 'የትራንዛክሽን ቁጥሩ ወይም ደረሰኙ ትክክል አይደለም። እባክዎ እንደገና ይላኩ።'
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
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

-- Sample Seed Data for Payment Submissions
INSERT INTO public.payment_submissions (
    id, user_phone, student_name, grade, package_type, payment_method,
    transaction_ref, amount_paid, status, submitted_at, verified_at, admin_notes
)
VALUES
(
    'pay_1001_demo', '0911223344', 'Abebe Kebede', 12, 'Grade 12 VIP All Subjects',
    'telebirr', 'TELE_4982194821', 350.00, 'pending',
    timezone('utc'::text, now()) - interval '30 minutes', NULL, NULL
),
(
    'pay_1002_demo', '0922334455', 'Bethlehem Tadesse', 11, 'All Subjects Complete VIP',
    'cbe', 'CBE_FT243019842', 499.00, 'approved',
    timezone('utc'::text, now()) - interval '4 hours',
    timezone('utc'::text, now()) - interval '3 hours',
    'ክፍያዎ በንግድ ባንክ ተረጋግጦ ጥቅልዎ ተከፍቷል!'
),
(
    'pay_1003_demo', '0933445566', 'Yohannes Mengistu', 10, 'Grade 10 Video Package',
    'telebirr', 'TXN-INVALID', 299.00, 'rejected',
    timezone('utc'::text, now()) - interval '1 day',
    timezone('utc'::text, now()) - interval '20 hours',
    'የትራንዛክሽን ቁጥሩ በቴሌብር ሲስተም አልተገኘም። እባክዎ ትክክለኛውን ደረሰኝ ስክሪንሾት እንደገና ይላኩ።'
)
ON CONFLICT (id) DO NOTHING;
-- ==============================================================================
-- 14. TABLE: price_plans (የዋጋ እና የጥቅል መረጃዎች - Dynamic In-App HTML & Plans)
-- ==============================================================================
-- ============================================================================
-- ETHIO CONCEPT CENTER - DEDICATED PRICE PLANS SQL TEMPLATE
-- Run this in your Supabase SQL Editor to create and populate `price_plans`
-- ============================================================================

-- 1. Create the `price_plans` table if it doesn't already exist
CREATE TABLE IF NOT EXISTS public.price_plans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    grade INTEGER, -- 9, 10, 11, 12, or NULL for all grades
    title TEXT NOT NULL,
    html_content TEXT NOT NULL,
    price_plan_html TEXT,
    telegram_url TEXT DEFAULT 'https://t.me/smart_x_help',
    bank_info TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Enable Row-Level Security (RLS) & Grant Read Permissions to Anonymous Students
ALTER TABLE public.price_plans ENABLE ROW LEVEL SECURITY;

DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE tablename = 'price_plans' AND policyname = 'Allow public read access to active price plans'
    ) THEN
        CREATE POLICY "Allow public read access to active price plans" 
        ON public.price_plans 
        FOR SELECT 
        USING (is_active = true);
    END IF;
END $$;

-- 3. Clear older sample data if needed (Optional)
-- DELETE FROM public.price_plans WHERE title LIKE '%Ethio Concept%';

-- 4. INSERT / UPDATE Modern, Responsive White-Theme HTML/CSS Pricing Packages

-- (A) GENERAL / ALL GRADES MASTER PACKAGE (Grade 9 - 12)
INSERT INTO public.price_plans (
    grade,
    title,
    telegram_url,
    bank_info,
    is_active,
    html_content,
    price_plan_html
) VALUES (
    NULL,
    'Ethio Concept Center - All Grades Premium Packages',
    'https://t.me/smart_x_help',
    'Telebirr: 0911223344 (Habtamu Y.) | CBE: 1000123456789 (Ethio Concept Center)',
    TRUE,
    $HTML$
<div style="background-color: #ffffff; padding: 16px 14px; border-radius: 20px; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; color: #0f172a;">
  
  <!-- Header Banner -->
  <div style="text-align: center; margin-bottom: 16px;">
    <span style="display: inline-block; background-color: #ecfdf5; color: #059669; font-size: 11px; font-weight: 800; padding: 4px 14px; border-radius: 20px; border: 1px solid #a7f3d0; letter-spacing: 0.3px;">
      ETHIO CONCEPT CENTER PREMIUM
    </span>
    <h2 style="font-size: 20px; font-weight: 900; margin: 8px 0 4px 0; color: #0f172a; letter-spacing: -0.3px;">
      የትምህርት ፓኬጆች (Learning Plans)
    </h2>
    <p style="font-size: 12px; color: #64748b; margin: 0; line-height: 1.4;">
      ክፍል 1 ነፃ ነው! የቀሪ ክፍሎችን በቴሌግራም ወይም በቀጥታ ባንክ ይክፈቱ
    </p>
  </div>

  <!-- Package Card 1: ነጠላ ትምህርት (Single Subject) -->
  <div style="background-color: #ffffff; border: 1.5px solid #e2e8f0; border-radius: 16px; padding: 14px; margin-bottom: 12px; box-shadow: 0 4px 12px rgba(0,0,0,0.03);">
    <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 6px;">
      <div>
        <span style="background-color: #e0f2fe; color: #0284c7; font-size: 10px; font-weight: 800; padding: 2px 7px; border-radius: 6px;">1 SUBJECT</span>
        <h3 style="font-size: 15px; font-weight: 800; color: #0f172a; margin: 4px 0 0 0;">1 የትምህርት ዓይነት ሙሉ ኮርስ</h3>
      </div>
      <div style="text-align: right;">
        <span style="font-size: 18px; font-weight: 900; color: #0284c7;">250 ETB</span>
        <div style="font-size: 9.5px; color: #94a3b8; font-weight: 600;">ለአንድ ስልክ ቋሚ</div>
      </div>
    </div>
    <p style="font-size: 11.5px; color: #64748b; margin: 0 0 8px 0; line-height: 1.4;">
      የመረጡትን አንድ ትምህርት ሙሉ ቪዲዮዎች፣ ማጠቃለያዎችና ጥያቄዎች።
    </p>
    <div style="background-color: #f8fafc; border-radius: 10px; padding: 8px 10px; font-size: 11px; color: #334155; line-height: 1.6;">
      • ሁሉንም ዩኒቶች (Unit 1 - Final Unit)<br/>
      • አጫጭር ማጠቃለያ ኖቶችና Worksheet ከነመልሱ<br/>
      • ቋሚ መዳረሻ (Lifetime Access on 1 Phone)
    </div>
  </div>

  <!-- Package Card 2: ሙሉ የክፍሉ ትምህርቶች (All Subjects - Recommended) -->
  <div style="background-color: #f0fdf4; border: 2px solid #10b981; border-radius: 16px; padding: 14px; margin-bottom: 14px; box-shadow: 0 6px 18px rgba(16,185,129,0.12);">
    <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 6px;">
      <div>
        <span style="background-color: #10b981; color: #ffffff; font-size: 9.5px; font-weight: 900; padding: 2px 8px; border-radius: 6px;">ተመራጭ ጥቅል (POPULAR)</span>
        <h3 style="font-size: 16px; font-weight: 900; color: #065f46; margin: 4px 0 0 0;">ሙሉ የክፍሉ ትምህርቶች (All Subjects)</h3>
      </div>
      <div style="text-align: right;">
        <span style="font-size: 20px; font-weight: 900; color: #047857;">700 ETB</span>
        <div style="font-size: 9.5px; color: #059669; font-weight: 700;">ሁሉንም ያካትታል</div>
      </div>
    </div>
    <p style="font-size: 11.5px; color: #475569; margin: 0 0 8px 0; line-height: 1.4;">
      የክፍሉን ፊዚክስ፣ ኬሚስትሪ፣ ባዮሎጂ፣ ሂሳብ እና እንግሊዝኛ ሙሉ ለሙሉ ያካተተ የተሟላ ጥቅል።
    </p>
    <div style="background-color: #ffffff; border-radius: 10px; padding: 8px 10px; font-size: 11px; color: #065f46; font-weight: 600; line-height: 1.6; border: 1px solid #d1fae5;">
      ✓ የሁሉም ትምህርቶች ቪዲዮዎችና ዩኒቶች<br/>
      ✓ ማትሪክና ኢንትራንስ ፈተና ዝግጅት (Entrance Prep)<br/>
      ✓ ኦፍላይን የማውረድ (Download) ፈቃድ
    </div>
  </div>

  <!-- Bank Payment Details Box -->
  <div style="background-color: #f8fafc; border: 1.2px solid #e2e8f0; border-radius: 14px; padding: 12px; margin-bottom: 14px;">
    <div style="font-size: 12px; font-weight: 800; color: #0f172a; margin-bottom: 6px;">
      💳 የክፍያ አማራጮች (Bank Accounts):
    </div>
    <div style="font-size: 11.5px; color: #334155; line-height: 1.65;">
      • <b>Telebirr:</b> 0911223344 (Habtamu Y.)<br/>
      • <b>CBE (ንግድ ባንክ):</b> 1000123456789 (Ethio Concept Center)
    </div>
    <div style="margin-top: 6px; font-size: 10.5px; color: #64748b; line-height: 1.4;">
      * ክፍያ ከፈጸሙ በኋላ የክፍያ ደረሰኙን (Screenshot) ወይም ስልክ ቁጥርዎን በቴሌግራም ይላኩልን፤ በደቂቃዎች ውስጥ ይከፈታል።
    </div>
  </div>

  <!-- Telegram Contact CTA Button -->
  <div style="text-align: center;">
    <a href="https://t.me/smart_x_help" style="display: block; background-color: #0088cc; color: #ffffff; text-decoration: none; font-size: 14px; font-weight: 800; padding: 12px 18px; border-radius: 14px; box-shadow: 0 4px 12px rgba(0,136,204,0.3);">
      💬 በቴሌግራም አድሚኑን አግኝ (Contact Admin)
    </a>
  </div>

</div>
$HTML$,
    $HTML$
<div style="background-color: #ffffff; padding: 16px 14px; border-radius: 20px; font-family: sans-serif; color: #0f172a;">
  <div style="text-align: center; margin-bottom: 16px;">
    <span style="background-color: #ecfdf5; color: #059669; font-size: 11px; font-weight: 800; padding: 4px 12px; border-radius: 12px;">ETHIO CONCEPT CENTER</span>
    <h2 style="font-size: 19px; font-weight: 900; margin: 6px 0; color: #0f172a;">Grade 9 - 12 Packages</h2>
  </div>
  <div style="background-color: #f0fdf4; border: 2px solid #10b981; border-radius: 14px; padding: 12px; margin-bottom: 12px;">
    <div style="font-weight: 900; font-size: 15px; color: #065f46;">All Subjects Pack — 700 ETB</div>
    <div style="font-size: 11.5px; color: #047857;">Unit 1 is 100% Free! Unlock remaining units permanently.</div>
  </div>
</div>
$HTML$
);

-- (B) GRADE 12 MATRIC ENTRANCE SPECIAL PACKAGE
INSERT INTO public.price_plans (
    grade,
    title,
    telegram_url,
    bank_info,
    is_active,
    html_content,
    price_plan_html
) VALUES (
    12,
    'Grade 12 Entrance & Matric Special Pack',
    'https://t.me/smart_x_help',
    'Telebirr: 0911223344 (Habtamu Y.) | CBE: 1000123456789 (Ethio Concept Center)',
    TRUE,
    $HTML$
<div style="background-color: #ffffff; padding: 16px 14px; border-radius: 20px; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; color: #0f172a;">
  <div style="text-align: center; margin-bottom: 16px;">
    <span style="background-color: #f3e8ff; color: #7c3aed; font-size: 11px; font-weight: 800; padding: 4px 14px; border-radius: 20px; border: 1px solid #ddd6fe;">
      GRADE 12 ENTRANCE PREP
    </span>
    <h2 style="font-size: 20px; font-weight: 900; margin: 8px 0 4px 0; color: #0f172a;">
      የ 12ኛ ክፍል ኢንትራንስ ዝግጅት ጥቅል
    </h2>
    <p style="font-size: 12px; color: #64748b; margin: 0;">
      የብሔራዊ ፈተና (Entrance Exam) ከፍተኛ ውጤት ማምጫ ልዩ ኮርስ
    </p>
  </div>

  <!-- Plan: Grade 12 Complete Stream Pack -->
  <div style="background-color: #faf5ff; border: 2px solid #8b5cf6; border-radius: 16px; padding: 14px; margin-bottom: 14px; box-shadow: 0 6px 16px rgba(139,92,246,0.12);">
    <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 6px;">
      <div>
        <span style="background-color: #8b5cf6; color: #ffffff; font-size: 9px; font-weight: 900; padding: 2px 7px; border-radius: 6px;">MATRIC MASTER</span>
        <h3 style="font-size: 16px; font-weight: 900; color: #5b21b6; margin: 4px 0 0 0;">Natural & Social Stream Pack</h3>
      </div>
      <div style="text-align: right;">
        <span style="font-size: 20px; font-weight: 900; color: #6d28d9;">800 ETB</span>
        <div style="font-size: 9px; color: #7c3aed; font-weight: 700;">ሙሉ አመት</div>
      </div>
    </div>
    <div style="background-color: #ffffff; border-radius: 10px; padding: 8px 10px; font-size: 11px; color: #5b21b6; font-weight: 600; line-height: 1.6; border: 1px solid #ede9fe;">
      ✓ የ 10 አመት ያለፉ ኢንትራንስ ጥያቄዎች በቪዲዮ ማብራሪያ<br/>
      ✓ አጫጭር Formula Sheets & Model Exams<br/>
      ✓ ኦፍላይን የማውረድ መዳረሻ (Offline Video Vault)
    </div>
  </div>

  <!-- Payment Box -->
  <div style="background-color: #f8fafc; border: 1.2px solid #e2e8f0; border-radius: 14px; padding: 12px; margin-bottom: 14px;">
    <div style="font-size: 12px; font-weight: 800; color: #0f172a; margin-bottom: 6px;">💳 የክፍያ አማራጮች:</div>
    <div style="font-size: 11.5px; color: #334155; line-height: 1.6;">
      • <b>Telebirr:</b> 0911223344 (Habtamu Y.)<br/>
      • <b>CBE (ንግድ ባንክ):</b> 1000123456789 (Ethio Concept Center)
    </div>
  </div>

  <div style="text-align: center;">
    <a href="https://t.me/smart_x_help" style="display: block; background-color: #0088cc; color: #ffffff; text-decoration: none; font-size: 14px; font-weight: 800; padding: 12px 18px; border-radius: 14px;">
      💬 በቴሌግራም አድሚኑን አግኝ (Contact Admin)
    </a>
  </div>
</div>
$HTML$,
    $HTML$<div>Grade 12 Entrance Pack</div>$HTML$
);

-- ==============================================================================
-- 15. TABLE: question_reports (የጥያቄ ስህተት ማሳወቂያ ሰንጠረዥ - Grade 12 Entrance Exam)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.question_reports (
    id TEXT PRIMARY KEY,
    question_id TEXT NOT NULL,
    grade INTEGER NOT NULL DEFAULT 12,
    stream TEXT DEFAULT 'Natural',
    subject TEXT NOT NULL,
    question_number INTEGER DEFAULT 1,
    question_excerpt TEXT,
    report_reason TEXT NOT NULL,
    details TEXT DEFAULT '',
    reporter_phone TEXT DEFAULT '',
    reporter_name TEXT DEFAULT 'Student',
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'reviewed', 'resolved', 'dismissed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_question_reports_subject ON public.question_reports (grade, subject);
CREATE INDEX IF NOT EXISTS idx_question_reports_question ON public.question_reports (question_id);
CREATE INDEX IF NOT EXISTS idx_question_reports_status ON public.question_reports (status);

ALTER TABLE public.question_reports ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public read for question_reports" ON public.question_reports;
CREATE POLICY "Allow public read for question_reports"
ON public.question_reports FOR SELECT USING (true);

DROP POLICY IF EXISTS "Allow public insert for question_reports" ON public.question_reports;
CREATE POLICY "Allow public insert for question_reports"
ON public.question_reports FOR INSERT WITH CHECK (true);

-- ==============================================================================
-- 16. TABLE: exam_questions (የብሔራዊ እና ሞዴል ፈተና ጥያቄዎች - Grade 12 Entrance Mode)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.exam_questions (
    id TEXT PRIMARY KEY,
    grade INTEGER NOT NULL DEFAULT 12 CHECK (grade IN (9, 10, 11, 12)),
    stream TEXT DEFAULT 'General',
    subject TEXT NOT NULL,
    unit_number INTEGER DEFAULT 1,
    question_number INTEGER NOT NULL DEFAULT 1,
    order_index INTEGER NOT NULL DEFAULT 1,
    question_type TEXT NOT NULL DEFAULT 'multiple_choice',
    question_text TEXT NOT NULL,
    question_image_url TEXT,
    options JSONB NOT NULL DEFAULT '[]'::jsonb,
    correct_answer TEXT,
    explanation TEXT,
    year TEXT,
    exam_category TEXT DEFAULT 'entrance_12',
    topic TEXT,
    difficulty TEXT DEFAULT 'medium',
    time_limit_seconds INTEGER DEFAULT 60,
    is_free BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_exam_questions_grade_subject ON public.exam_questions (grade, subject, question_number);

ALTER TABLE public.exam_questions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public Read Exam Questions" ON public.exam_questions;
CREATE POLICY "Public Read Exam Questions"
ON public.exam_questions FOR SELECT USING (true);

-- ==============================================================================
-- 17. TABLE: app_announcements (የመነሻ ገጽ ማስታወቂያዎች እና ሊንኮች - Home Notifications)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.app_announcements (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    category TEXT NOT NULL DEFAULT 'general' CHECK (category IN ('general', 'exam', 'video', 'update', 'urgent')),
    link_url TEXT,                                       -- External / Telegram / YouTube / Drive link
    link_label TEXT,                                     -- Button label e.g. 'Open Telegram Channel'
    target_grade INTEGER,                                -- NULL = All Grades, or 9 / 10 / 11 / 12
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.app_announcements
    ADD COLUMN IF NOT EXISTS link_url TEXT,
    ADD COLUMN IF NOT EXISTS link_label TEXT,
    ADD COLUMN IF NOT EXISTS target_grade INTEGER,
    ADD COLUMN IF NOT EXISTS category TEXT NOT NULL DEFAULT 'general',
    ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT true;

CREATE INDEX IF NOT EXISTS idx_app_announcements_active ON public.app_announcements (is_active, created_at DESC);

ALTER TABLE public.app_announcements ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public Read Active Announcements" ON public.app_announcements;
CREATE POLICY "Public Read Active Announcements"
ON public.app_announcements FOR SELECT USING (is_active = true);

INSERT INTO public.app_announcements (id, title, message, category, link_url, link_label, target_grade, is_active)
VALUES
(
    'ann_welcome_2026',
    'Grade 12 Entrance Exam Mode & Offline Ready!',
    'Practice Natural & Social stream National Entrance exams offline and compete on the live Leaderboard. Join our Telegram community for weekly study tips and updates.',
    'exam',
    'https://t.me/SmartX_Discussion',
    'Join Telegram Channel',
    NULL,
    true
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 5. Verification Query
-- ============================================================================
SELECT id, grade, title, is_active, updated_at FROM public.price_plans;
