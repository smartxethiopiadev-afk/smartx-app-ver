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
    phone_number TEXT PRIMARY KEY,                       -- e.g. '09xxxxxxxx'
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
    play_link TEXT,                                      -- Dedicated playback URL (YouTube / Direct Stream)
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
    ADD COLUMN IF NOT EXISTS youtube_video_id TEXT,
    ADD COLUMN IF NOT EXISTS play_link TEXT;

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
    play_link TEXT,
    download_url TEXT,
    youtube_video_id TEXT,
    storage_path TEXT,
    thumbnail_url TEXT,
    price_plan_html TEXT,                                -- Responsive HTML የዋጋ ሰንጠረዥ
    bank_account_info TEXT,                              -- የባንክ ሂሳብ ቁጥሮች
    telegram_admin_url TEXT DEFAULT '',
    duration_text TEXT NOT NULL DEFAULT '5 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.app_tutorials
    ADD COLUMN IF NOT EXISTS download_url TEXT,
    ADD COLUMN IF NOT EXISTS youtube_video_id TEXT,
    ADD COLUMN IF NOT EXISTS storage_path TEXT,
    ADD COLUMN IF NOT EXISTS play_link TEXT;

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

    -- 1. VIP / All Grades (9-12 + Exam Mode)
    IF v_pkg IN ('pkg_all_grades', 'all_grades', 'all_inclusive', 'pkg_all_inclusive', 'all')
       OR v_pkg LIKE '%vip%'
       OR v_pkg LIKE '%all_grades%'
       OR v_pkg LIKE '%all grades%'
       OR v_pkg LIKE '%9-12%' THEN
        RETURN 'pkg_all_grades';
    END IF;

    -- 2. Grade 12 Exam Mode (Combined, Natural-only, Social-only)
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

    -- 3. Subject-specific package (e.g. pkg_g12_mathematics)
    v_match := regexp_match(v_pkg, '^(?:pkg_)?(?:grade_|g)?(9|10|11|12)[_\s-]+([a-z][a-z0-9_]+)$');
    IF v_match IS NOT NULL AND v_match[2] NOT IN ('exam', 'mode', 'video', 'pdf', 'notes') THEN
        RETURN 'pkg_g' || v_match[1] || '_' || v_match[2];
    END IF;

    -- 4. Full Grade package (pkg_grade_9 .. pkg_grade_12)
    v_match := regexp_match(v_pkg, '^(?:pkg_)?(?:grade|g)[_\s-]?(9|10|11|12)$');
    IF v_match IS NOT NULL THEN
        RETURN 'pkg_grade_' || v_match[1];
    END IF;

    -- 5. Generic receipt label fallback
    IF v_pkg IN ('all_subjects', 'all subjects', 'receipt submission') OR v_pkg LIKE '%full grade%' THEN
        RETURN 'pkg_grade_' || v_grade;
    END IF;

    RETURN v_pkg;
END;
$$;

GRANT EXECUTE ON FUNCTION public.normalize_package_id(TEXT, INTEGER) TO anon, authenticated;

-- ==============================================================================
-- 7. SECURE DATABASE PROCEDURE: activate_student_package
-- ==============================================================================
-- ይህ ፈንክሽን የጥቅል ማግበርን በ 'students' ሠንጠረዥ ላይ በቀጥታ ያከናውናል፦
-- 1. የቆይታ ቀናቱን (duration_days ወይም duration_minutes) ይቀበላል (ከ 5 ደቂቃ እስከ 3 ዓመታት)።
-- 2. ቆጠራውን አክቲቭ ከተደረገበት ሰዓት (now()) ጀምሮ ያሰላል።
-- 3. ፓኬጆችን በአንድ ወጥ ስም (Canonical Package ID) ወደ unlocked_packages ይጨምራል።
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

    -- 1. Expiration Calculation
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

    -- 2. Dynamic Package Array Append without duplicates (always canonical ID):
    v_packages := COALESCE(v_student_rec.unlocked_packages, '{}'::TEXT[]);
    IF v_canonical_pkg IS NOT NULL AND trim(v_canonical_pkg) <> '' AND NOT (v_canonical_pkg = ANY(v_packages)) THEN
        v_packages := array_append(v_packages, v_canonical_pkg);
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
        'package_id', v_canonical_pkg,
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
    id, title, video_type, video_url, play_link, thumbnail_url, duration_text, order_index, is_active,
    price_plan_html, bank_account_info, telegram_admin_url
) VALUES (
    'tut_how_to_start_01',
    'እንዴት እንደሚጀመር - የመተግበሪያው አጠቃቀም ሙሉ መመሪያ (How to Start)',
    'how_to_start',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?w=800&auto=format&fit=crop&q=80',
    '4 mins',
    1,
    true,
    '<!DOCTYPE html><html><head><meta charset="utf-8"><style>* { box-sizing: border-box; margin: 0; padding: 0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; } body { background: #0F172A; color: #F8FAFC; padding: 16px; line-height: 1.5; } .header-banner { background: linear-gradient(135deg, #0284C7, #0369A1); padding: 18px; border-radius: 16px; text-align: center; margin-bottom: 20px; } .header-banner h1 { font-size: 20px; font-weight: 800; color: #fff; margin-bottom: 4px; } .card-grid { display: grid; grid-template-columns: 1fr; gap: 14px; margin-bottom: 22px; } .plan-card { background: #1E293B; border: 1.5px solid #334155; border-radius: 16px; padding: 18px; position: relative; } .plan-card.featured { border-color: #10B981; background: linear-gradient(180deg, #132E27 0%, #1E293B 100%); } .badge { position: absolute; top: -11px; right: 16px; background: #10B981; color: #fff; font-size: 11px; font-weight: 800; padding: 3px 10px; border-radius: 12px; } .plan-name { font-size: 17px; font-weight: 800; color: #fff; margin-bottom: 6px; } .price { font-size: 24px; font-weight: 900; color: #38BDF8; margin-bottom: 12px; } .bank-section { background: #1E293B; border: 1px solid #334155; border-radius: 16px; padding: 18px; margin-bottom: 18px; } .bank-row { background: #0F172A; border: 1px solid #334155; border-radius: 12px; padding: 12px; margin-bottom: 10px; } .bank-acc { font-size: 15px; font-weight: 900; color: #38BDF8; margin-top: 3px; }</style></head><body><div class="header-banner"><h1>Ethio Concept Center • የክፍያ እቅዶች</h1><p>የማትሪክ እና የከፍተኛ ውጤት ማረጋገጫ የትምህርት ጥቅሎች</p></div><div class="card-grid"><div class="plan-card"><div class="plan-name">1. የቪዲዮ ትምህርት ጥቅል (Video Only)</div><div class="price">299 ETB <span>/ አመት</span></div></div><div class="plan-card featured"><div class="badge">🔥 COMPLETE VIP</div><div class="plan-name">2. ሙሉ የትምህርት ጥቅል (Complete VIP)</div><div class="price">499 ETB <span>/ አመት</span></div></div></div><div class="bank-section"><div class="bank-row"><div>የኢትዮጵያ ንግድ ባንክ (CBE)</div><div class="bank-acc">1000xxxxxxxxx</div><div>ስም፡ Ethio Concept Center</div></div><div class="bank-row"><div>ቴሌብር (Telebirr)</div><div class="bank-acc">09xxxxxxxx</div><div>ስም፡ Ethio Concept Center</div></div></div></body></html>',
    'CBE Bank: 1000xxxxxxxxx (Ethio Concept Center)\nTelebirr: 09xxxxxxxx (Ethio Concept Center)',
    ''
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
    report TEXT DEFAULT '',                              -- Summary report status / notes for student progress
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
    ADD COLUMN IF NOT EXISTS exam_12_updated_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS report TEXT DEFAULT '';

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
    'Student Demo 1', '09xxxxxxxx', 'high', 'resolved',
    'እናመሰግናለን! የቀመሩ ግድፈት በዳታቤዝ ላይ ተስተካክሏል።'
),
(
    '#ECC-1002', 'feedback', 'Content Quality', 5, 'Grade 11', 'Physics', 2,
    'Great explanation on Newton laws and friction',
    'The practice questions are very aligned with the national matric exam format.',
    'Student Demo 2', '09xxxxxxxx', 'normal', 'under_review',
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
    '09xxxxxxxx_g12_mathematics', '09xxxxxxxx', 'Student Demo 1', 12, 'Mathematics', 6, 6,
    60, 94, 4, 91, 6, 4, 14, 93, 'mastered', timezone('utc'::text, now()) - interval '18 minutes'
),
(
    '09xxxxxxxx_g12_physics', '09xxxxxxxx', 'Student Demo 2', 12, 'Physics', 6, 5,
    50, 88, 3, 85, 5, 3, 9, 86, 'mastered', timezone('utc'::text, now()) - interval '2 hours'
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

-- Helper: Maps a payment submission's package_type & grade to ONE canonical package ID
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
    'pay_1001_demo', '09xxxxxxxx', 'Student Demo 1', 12, 'Grade 12 VIP All Subjects',
    'telebirr', 'TELE_4982194821', 350.00, 'pending',
    timezone('utc'::text, now()) - interval '30 minutes', NULL, NULL
),
(
    'pay_1002_demo', '09xxxxxxxx', 'Student Demo 2', 11, 'All Subjects Complete VIP',
    'cbe', 'CBE_FT243019842', 499.00, 'approved',
    timezone('utc'::text, now()) - interval '4 hours',
    timezone('utc'::text, now()) - interval '3 hours',
    'ክፍያዎ በንግድ ባንክ ተረጋግጦ ጥቅልዎ ተከፍቷል!'
),
(
    'pay_1003_demo', '09xxxxxxxx', 'Student Demo 3', 10, 'Grade 10 Video Package',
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
    package_id TEXT UNIQUE,                 -- Canonical ID: pkg_grade_9, pkg_grade_10, pkg_grade_11, pkg_grade_12, pkg_exam_12, pkg_exam_12_natural, pkg_exam_12_social, pkg_all_grades
    grade INTEGER,                          -- 9, 10, 11, 12, or NULL for all grades
    title TEXT NOT NULL,
    price_etb NUMERIC(10, 2) DEFAULT 0.0,
    html_content TEXT NOT NULL,
    price_plan_html TEXT,
    telegram_url TEXT DEFAULT '',
    bank_info TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Safe migration for existing `price_plans` deployments
ALTER TABLE public.price_plans
    ADD COLUMN IF NOT EXISTS package_id TEXT,
    ADD COLUMN IF NOT EXISTS price_etb NUMERIC(10, 2) DEFAULT 0.0;

CREATE INDEX IF NOT EXISTS idx_price_plans_active_grade
    ON public.price_plans (is_active, grade, updated_at DESC);

-- 2. Enable Row-Level Security (RLS) & Grant Read Permissions to Anonymous Students
ALTER TABLE public.price_plans ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public read access to active price plans" ON public.price_plans;
CREATE POLICY "Allow public read access to active price plans"
    ON public.price_plans
    FOR SELECT
    USING (is_active = true);

-- 4. INSERT / UPDATE Full-Screen Responsive HTML/CSS Pricing Packages

-- (A) GENERAL / ALL GRADES MASTER PACKAGE (Grade 9 - 12 + Exam Mode)
INSERT INTO public.price_plans (
    package_id,
    grade,
    title,
    price_etb,
    telegram_url,
    bank_info,
    is_active,
    html_content,
    price_plan_html
) VALUES (
    'pkg_all_grades',
    NULL,
    'Ethio Concept Center - All Grades & Exam Mode Packages',
    1200.00,
    '',
    'Telebirr: 09xxxxxxxx (Ethio Concept Center) | CBE: 1000xxxxxxxxx (Ethio Concept Center)',
    TRUE,
    $HTML$
<!DOCTYPE html>
<html lang="am">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    html, body {
      width: 100%;
      min-height: 100vh;
      background: linear-gradient(180deg, #f8fafc 0%, #eef6ff 100%);
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      color: #0f172a;
    }
    .page { width: 100%; min-height: 100vh; padding: 18px 16px 32px; }
    .hero {
      width: 100%;
      text-align: center;
      margin-bottom: 16px;
      padding: 20px 16px;
      background: linear-gradient(135deg, #0284c7, #0ea5e9);
      border-radius: 20px;
      color: #ffffff;
      box-shadow: 0 10px 24px rgba(2, 132, 199, 0.22);
    }
    .badge {
      display: inline-block;
      background: rgba(255,255,255,0.22);
      color: #ffffff;
      font-size: 11px;
      font-weight: 800;
      padding: 4px 12px;
      border-radius: 999px;
    }
    .hero h2 { font-size: 20px; font-weight: 900; margin: 10px 0 6px; }
    .hero p { font-size: 12.5px; opacity: 0.95; line-height: 1.45; }
    .card {
      width: 100%;
      background: #ffffff;
      border: 1.5px solid #e2e8f0;
      border-radius: 18px;
      padding: 16px;
      margin-bottom: 12px;
      box-shadow: 0 4px 14px rgba(15, 23, 42, 0.04);
    }
    .card.featured {
      background: #f0fdf4;
      border: 2px solid #10b981;
    }
    .row { display: flex; justify-content: space-between; align-items: center; gap: 10px; margin-bottom: 8px; }
    .tag { display: inline-block; font-size: 10px; font-weight: 800; padding: 3px 8px; border-radius: 8px; background: #e0f2fe; color: #0284c7; }
    .tag.green { background: #10b981; color: #ffffff; }
    .tag.purple { background: #f3e8ff; color: #7c3aed; }
    .title { font-size: 15.5px; font-weight: 800; color: #0f172a; margin-top: 4px; }
    .price { font-size: 18px; font-weight: 900; color: #0284c7; white-space: nowrap; }
    .price.green { color: #047857; }
    .list { background: #f8fafc; border-radius: 12px; padding: 10px 12px; font-size: 12px; color: #334155; line-height: 1.65; }
    .bank {
      background: #0f172a;
      color: #f8fafc;
      border-radius: 18px;
      padding: 16px;
      margin-top: 14px;
      font-size: 12.5px;
      line-height: 1.7;
    }
    .bank h4 { font-size: 14px; margin-bottom: 6px; color: #38bdf8; }
  </style>
</head>
<body>
  <div class="page">
    <div class="hero">
      <span class="badge">ETHIO CONCEPT CENTER</span>
      <h2>የትምህርት እና የፈተና ፓኬጆች</h2>
      <p>ክፍል 1 ነፃ ነው! ደረሰኝ በመላክ የፈለጉትን ክፍል ወይም Grade 12 Exam Mode ይክፈቱ።</p>
    </div>

    <div class="card">
      <div class="row">
        <div>
          <span class="tag">GRADE 9 / 10 / 11</span>
          <div class="title">ሙሉ የአንድ ክፍል ጥቅል (pkg_grade_9..11)</div>
        </div>
        <div class="price">500 ETB</div>
      </div>
      <div class="list">
        ✓ ሁሉም ትምህርቶች (Unit 1 – Final Unit)<br/>
        ✓ Short Notes PDF፣ Quizzes እና Videos
      </div>
    </div>

    <div class="card">
      <div class="row">
        <div>
          <span class="tag purple">EXAM MODE 12</span>
          <div class="title">Grade 12 Social / Natural Exam Mode</div>
        </div>
        <div class="price">300 ETB</div>
      </div>
      <div class="list">
        ✓ pkg_exam_12_social (Social ብቻ) ወይም pkg_exam_12_natural (Natural ብቻ)<br/>
        ✓ pkg_exam_12 (ሁለቱንም Natural &amp; Social)
      </div>
    </div>

    <div class="card featured">
      <div class="row">
        <div>
          <span class="tag green">VIP ALL GRADES</span>
          <div class="title">ሁሉም ክፍሎች 9–12 + Exam Mode (pkg_all_grades)</div>
        </div>
        <div class="price green">1200 ETB</div>
      </div>
      <div class="list">
        ✓ ከ9ኛ – 12ኛ ክፍል ሁሉም ትምህርቶችና ኖቶች<br/>
        ✓ Grade 12 Natural &amp; Social Exam Mode + Offline Vault
      </div>
    </div>

    <div class="bank">
      <h4>💳 የክፍያ አማራጮች (Bank Accounts)</h4>
      • <b>Telebirr:</b> 09xxxxxxxx (Ethio Concept Center)<br/>
      • <b>CBE (ንግድ ባንክ):</b> 1000xxxxxxxxx (Ethio Concept Center)<br/>
      <small style="color:#94a3b8;">* ከከፈሉ በኋላ Account → Receipt Upload ላይ ደረሰኙን ይላኩ።</small>
    </div>
  </div>
</body>
</html>
$HTML$,
    $HTML$<div>Ethio Concept Center Full-Screen Packages</div>$HTML$
)
ON CONFLICT (package_id) DO UPDATE SET
    grade = EXCLUDED.grade,
    title = EXCLUDED.title,
    price_etb = EXCLUDED.price_etb,
    bank_info = EXCLUDED.bank_info,
    html_content = EXCLUDED.html_content,
    price_plan_html = EXCLUDED.price_plan_html,
    is_active = TRUE,
    updated_at = NOW();

-- (B) GRADE 12 ENTRANCE EXAM MODE PACKAGE (pkg_exam_12)
INSERT INTO public.price_plans (
    package_id,
    grade,
    title,
    price_etb,
    telegram_url,
    bank_info,
    is_active,
    html_content,
    price_plan_html
) VALUES (
    'pkg_exam_12',
    12,
    'Grade 12 Entrance & Exam Mode Pack',
    450.00,
    '',
    'Telebirr: 09xxxxxxxx (Ethio Concept Center) | CBE: 1000xxxxxxxxx (Ethio Concept Center)',
    TRUE,
    $HTML$
<!DOCTYPE html>
<html lang="am">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    html, body {
      width: 100%;
      min-height: 100vh;
      background: linear-gradient(180deg, #faf5ff 0%, #f8fafc 100%);
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      color: #0f172a;
    }
    .page { width: 100%; min-height: 100vh; padding: 18px 16px 32px; }
    .hero {
      width: 100%;
      text-align: center;
      margin-bottom: 16px;
      padding: 20px 16px;
      background: linear-gradient(135deg, #6d28d9, #8b5cf6);
      border-radius: 20px;
      color: #ffffff;
      box-shadow: 0 10px 24px rgba(109, 40, 217, 0.25);
    }
    .hero h2 { font-size: 20px; font-weight: 900; margin-bottom: 6px; }
    .hero p { font-size: 12.5px; opacity: 0.94; }
    .card {
      width: 100%;
      background: #ffffff;
      border: 1.5px solid #e9d5ff;
      border-radius: 18px;
      padding: 16px;
      margin-bottom: 12px;
    }
    .row { display: flex; justify-content: space-between; align-items: center; margin-bottom: 8px; }
    .title { font-size: 15.5px; font-weight: 800; color: #4c1d95; }
    .price { font-size: 18px; font-weight: 900; color: #7c3aed; }
    .desc { font-size: 12.5px; color: #475569; line-height: 1.55; }
    .bank {
      background: #0f172a;
      color: #ffffff;
      border-radius: 18px;
      padding: 16px;
      margin-top: 12px;
      font-size: 12.5px;
      line-height: 1.7;
    }
  </style>
</head>
<body>
  <div class="page">
    <div class="hero">
      <h2>የ12ኛ ክፍል ኢንትራንስ (Exam Mode)</h2>
      <p>Natural &amp; Social Stream Full Entrance Exams ከLeaderboard ጋር</p>
    </div>

    <div class="card">
      <div class="row">
        <span class="title">Grade 12 Social Exam Mode (pkg_exam_12_social)</span>
        <span class="price">300 ETB</span>
      </div>
      <p class="desc">✓ Social Maths, History, Geography, Economics, English, SAT — ከማብራሪያና Offline Download ጋር</p>
    </div>

    <div class="card">
      <div class="row">
        <span class="title">Grade 12 Natural Exam Mode (pkg_exam_12_natural)</span>
        <span class="price">300 ETB</span>
      </div>
      <p class="desc">✓ Natural Maths, Physics, Chemistry, Biology, English, SAT — ከማብራሪያና Offline Download ጋር</p>
    </div>

    <div class="card">
      <div class="row">
        <span class="title">Full Grade 12 + Exam Mode (pkg_grade_12)</span>
        <span class="price">700 ETB</span>
      </div>
      <p class="desc">✓ ሁሉም የ12ኛ ክፍል ቪዲዮዎች፣ Short Notes እና ሁለቱም Exam Modes</p>
    </div>

    <div class="bank">
      <b>Telebirr:</b> 09xxxxxxxx (Ethio Concept Center)<br/>
      <b>CBE:</b> 1000xxxxxxxxx (Ethio Concept Center)
    </div>
  </div>
</body>
</html>
$HTML$,
    $HTML$<div>Grade 12 Exam Mode Pack</div>$HTML$
)
ON CONFLICT (package_id) DO UPDATE SET
    grade = EXCLUDED.grade,
    title = EXCLUDED.title,
    price_etb = EXCLUDED.price_etb,
    bank_info = EXCLUDED.bank_info,
    html_content = EXCLUDED.html_content,
    price_plan_html = EXCLUDED.price_plan_html,
    is_active = TRUE,
    updated_at = NOW();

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
    'Practice Natural & Social stream National Entrance exams offline and compete on the live Leaderboard inside Ethio Concept Center.',
    'exam',
    '',
    'Explore Exams',
    NULL,
    true
)
ON CONFLICT (id) DO NOTHING;

-- ============================================================================
-- 5. Verification Query
-- ============================================================================
SELECT id, grade, title, is_active, updated_at FROM public.price_plans;
