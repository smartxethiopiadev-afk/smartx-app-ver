-- =========================================================================
-- Smart Learn Ethiopian - Complete Session Token (UUID) Database Migration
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

-- 6. Verification output
SELECT column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_name = 'students'
ORDER BY ordinal_position;
