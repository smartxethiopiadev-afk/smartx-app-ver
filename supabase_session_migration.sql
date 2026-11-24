-- =========================================================================
-- Ethio Concept Center (ኢትዮ ኮንሰፕት ሴንተር) - Complete Session Token (UUID) Database Migration
-- =========================================================================
-- ይህ ስክሪፕት በ 'students' table ላይ ያለውን የቆየውን 'device_id' column 
-- ሙሉ በሙሉ በ 'session_token' (UUID) ይቀይራል፤ እንዲሁም 'last_login_at' 
-- እና 'last_active_at' columns እዚሁ table ላይ ይጨምራል።
--
-- አጠቃቀም፦ Supabase Dashboard -> SQL Editor -> New Query -> Run
-- =========================================================================

-- 1. Ensure students table exists with base fields
CREATE TABLE IF NOT EXISTS public.students (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    phone_number TEXT NOT NULL UNIQUE,
    full_name TEXT NOT NULL,
    grade INTEGER NOT NULL DEFAULT 9,
    stream TEXT DEFAULT 'Natural',
    unlocked_packages TEXT[] DEFAULT '{}',
    subscription_status TEXT DEFAULT 'free',
    subscription_expires_at TIMESTAMP WITH TIME ZONE,
    is_active BOOLEAN DEFAULT true NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 2. Add modern Session Token, password, and timestamps columns to students table
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS session_token TEXT;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS password_hash TEXT;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS password_salt TEXT;
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS last_login_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());
ALTER TABLE public.students ADD COLUMN IF NOT EXISTS last_active_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now());

-- 3. Migrate data from old device_id column and safely remove device_id
DO $$
BEGIN
    -- If device_id column exists, copy data into session_token
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_name = 'students'
        AND column_name = 'device_id'
    ) THEN
        UPDATE public.students 
        SET session_token = device_id 
        WHERE session_token IS NULL AND device_id IS NOT NULL;

        -- Drop legacy device_id column as requested
        ALTER TABLE public.students DROP COLUMN device_id;
        RAISE NOTICE 'Legacy device_id column successfully migrated and removed from students table.';
    END IF;
END $$;

-- 4. Create high-performance indexes on students table
CREATE INDEX IF NOT EXISTS idx_students_phone_number ON public.students(phone_number);
CREATE INDEX IF NOT EXISTS idx_students_session_token ON public.students(session_token);
CREATE INDEX IF NOT EXISTS idx_students_grade ON public.students(grade);

-- 5. Update student_credentials & user_subscriptions if present
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.tables WHERE table_name = 'student_credentials'
    ) THEN
        ALTER TABLE public.student_credentials ADD COLUMN IF NOT EXISTS session_token TEXT;
        IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'student_credentials' AND column_name = 'device_id') THEN
            UPDATE public.student_credentials SET session_token = device_id WHERE session_token IS NULL;
            ALTER TABLE public.student_credentials DROP COLUMN device_id;
        END IF;
    END IF;

    IF EXISTS (
        SELECT 1 FROM information_schema.tables WHERE table_name = 'user_subscriptions'
    ) THEN
        ALTER TABLE public.user_subscriptions ADD COLUMN IF NOT EXISTS session_token TEXT;
        IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'user_subscriptions' AND column_name = 'device_id') THEN
            UPDATE public.user_subscriptions SET session_token = device_id WHERE session_token IS NULL;
            ALTER TABLE public.user_subscriptions DROP COLUMN device_id;
        END IF;
    END IF;
END $$;

-- 6. Admin Direct Phone Upgrade Procedure & Quick SQL queries
CREATE OR REPLACE FUNCTION public.admin_upgrade_student_by_phone(
    target_phone TEXT,
    packages TEXT[],
    duration_days INT DEFAULT 365
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    clean_phone TEXT;
    alt_phone TEXT;
    updated_row public.students%ROWTYPE;
BEGIN
    clean_phone := regexp_replace(target_phone, '\s+', '', 'g');
    IF clean_phone LIKE '0%' THEN
        alt_phone := '+251' || substring(clean_phone from 2);
    ELSE
        alt_phone := clean_phone;
    END IF;

    UPDATE public.students
    SET unlocked_packages = array_cat(COALESCE(unlocked_packages, '{}'), packages),
        subscription_status = 'active',
        subscription_activated_at = timezone('utc'::text, now()),
        subscription_expires_at = timezone('utc'::text, now()) + (duration_days || ' days')::INTERVAL,
        updated_at = timezone('utc'::text, now())
    WHERE phone_number = clean_phone OR phone_number = alt_phone
    RETURNING * INTO updated_row;

    IF NOT FOUND THEN
        RETURN jsonb_build_object('success', false, 'message', 'Student with phone number not found');
    END IF;

    RETURN jsonb_build_object(
        'success', true,
        'phone_number', updated_row.phone_number,
        'full_name', updated_row.full_name,
        'unlocked_packages', updated_row.unlocked_packages,
        'expires_at', updated_row.subscription_expires_at
    );
END;
$$;

-- Example: Direct Admin Upgrade SQL Query:
-- UPDATE public.students
-- SET unlocked_packages = ARRAY['pkg_all_grades', 'pkg_grade_12'],
--     subscription_status = 'active',
--     subscription_activated_at = now(),
--     subscription_expires_at = now() + INTERVAL '365 days',
--     updated_at = now()
-- WHERE phone_number = '09xxxxxxxx';

-- 7. Verification output
SELECT column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_name = 'students'
ORDER BY ordinal_position;
