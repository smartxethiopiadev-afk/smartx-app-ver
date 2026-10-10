-- ==============================================================================
-- SMART LEARN ETHIOPIAN - PRODUCTION SUPABASE DATABASE SCHEMA
-- Direct Video URL & Storage Engine (No YouTube), Pure Session Token Security
-- ==============================================================================

-- 1. EXTENSIONS
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ==============================================================================
-- 2. TABLE: students (Pure Session Token & Single-Session Authentication)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.students (
    phone_number TEXT PRIMARY KEY,
    full_name TEXT NOT NULL,
    grade INTEGER NOT NULL DEFAULT 9 CHECK (grade IN (9, 10, 11, 12)),
    stream TEXT CHECK (stream IN ('Natural', 'Social', 'General')),
    password_hash TEXT,
    password_salt TEXT,
    session_token TEXT, -- Active RFC-4122 UUID v4 session token (NULL when logged out)
    is_active BOOLEAN NOT NULL DEFAULT true,
    unlocked_packages TEXT[] NOT NULL DEFAULT '{}',
    last_package_update TIMESTAMPTZ,
    last_login_at TIMESTAMPTZ,
    last_active_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Indexes for lightning fast lookups
CREATE INDEX IF NOT EXISTS idx_students_phone ON public.students (phone_number);
CREATE INDEX IF NOT EXISTS idx_students_session_token ON public.students (session_token);
CREATE INDEX IF NOT EXISTS idx_students_grade ON public.students (grade);
CREATE INDEX IF NOT EXISTS idx_students_is_active ON public.students (is_active);

-- ==============================================================================
-- 3. TABLE: videos (Curriculum Video Lessons for Grades 9, 10, 11, 12)
-- Direct MP4/CDN video files & Supabase Storage. Fully downloadable offline.
-- Includes cover_image_url for 16:9 Subject Cover Page banners.
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.videos (
    id TEXT PRIMARY KEY,
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
    part_number INTEGER NOT NULL DEFAULT 1,
    title TEXT NOT NULL,
    description TEXT, -- Detailed syllabus breakdown, formulas & timestamps
    cover_image_url TEXT, -- 16:9 Subject Cover Banner URL for the Video Subject Cover Page
    video_url TEXT, -- Direct MP4 / CDN URL for in-app streaming & offline download
    storage_path TEXT, -- Storage bucket path (e.g. 'lessons/grade12/math_u1_p1.mp4')
    thumbnail_url TEXT, -- Direct Image thumbnail URL (16:9 full cover)
    duration_text TEXT NOT NULL DEFAULT '15 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_downloadable BOOLEAN NOT NULL DEFAULT true,
    is_free BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Safe migration for existing databases to add cover_image_url and description
ALTER TABLE public.videos ADD COLUMN IF NOT EXISTS cover_image_url TEXT;
ALTER TABLE public.videos ADD COLUMN IF NOT EXISTS description TEXT;

-- Indexes for curriculum filtering and fast query performance
CREATE INDEX IF NOT EXISTS idx_videos_grade_subject ON public.videos (grade, subject);
CREATE INDEX IF NOT EXISTS idx_videos_grade_unit ON public.videos (grade, unit_number);
CREATE INDEX IF NOT EXISTS idx_videos_order ON public.videos (grade, subject, unit_number, part_number, order_index);

-- ==============================================================================
-- 4. TABLE: app_tutorials (App Overview, "How To Start" and "Motivation" Videos)
-- Direct MP4 video streaming & offline caching (Zero YouTube dependency)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.app_tutorials (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    video_type TEXT NOT NULL CHECK (video_type IN ('how_to_start', 'motivation', 'app_tutorial')),
    cover_image_url TEXT, -- 16:9 Clean Cover Banner URL
    video_url TEXT, -- Direct MP4 URL for playback & offline caching
    storage_path TEXT, -- Storage path if stored in Supabase storage bucket
    thumbnail_url TEXT, -- Direct Image URL
    price_plan_html TEXT, -- Dynamic HTML/CSS formatted pricing plan table & packages
    bank_account_info TEXT, -- Bank account numbers (CBE, Telebirr, Awash, etc.) for easy copying
    telegram_admin_url TEXT, -- Telegram Admin direct link for receipt submissions
    duration_text TEXT NOT NULL DEFAULT '5 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_downloadable BOOLEAN NOT NULL DEFAULT true,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.app_tutorials ADD COLUMN IF NOT EXISTS cover_image_url TEXT;
ALTER TABLE public.app_tutorials ADD COLUMN IF NOT EXISTS description TEXT;
ALTER TABLE public.app_tutorials ADD COLUMN IF NOT EXISTS price_plan_html TEXT;
ALTER TABLE public.app_tutorials ADD COLUMN IF NOT EXISTS bank_account_info TEXT;
ALTER TABLE public.app_tutorials ADD COLUMN IF NOT EXISTS telegram_admin_url TEXT;

-- Indexes for tutorial video types
CREATE INDEX IF NOT EXISTS idx_app_tutorials_type ON public.app_tutorials (video_type);
CREATE INDEX IF NOT EXISTS idx_app_tutorials_order ON public.app_tutorials (order_index);

-- ==============================================================================
-- 5. ROW LEVEL SECURITY (RLS) POLICIES
-- ==============================================================================
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_tutorials ENABLE ROW LEVEL SECURITY;

-- Allow public read access to videos and tutorials
CREATE POLICY "Public Read Videos" ON public.videos FOR SELECT USING (true);
CREATE POLICY "Public Read App Tutorials" ON public.app_tutorials FOR SELECT USING (is_active = true);

-- Allow student authentication operations
CREATE POLICY "Allow Student Registration and Login" ON public.students 
    FOR ALL USING (true) WITH CHECK (true);

-- ==============================================================================
-- 6. SAMPLE SEED DATA: app_tutorials (Direct MP4 Videos)
-- ==============================================================================
INSERT INTO public.app_tutorials (id, title, video_type, video_url, thumbnail_url, duration_text, order_index, is_downloadable, price_plan_html, bank_account_info, telegram_admin_url)
VALUES 
(
    'tut_how_to_start_01',
    'እንዴት እንደሚጀመር - የመተግበሪያው አጠቃቀም ሙሉ መመሪያ (How to Start)',
    'how_to_start',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?w=800&auto=format&fit=crop&q=80',
    '4 mins',
    1,
    true,
    '<div class="pricing-card"><div class="badge">🔥 Popular Choice</div><h2 class="plan-title">ሙሉ የትምህርት ጥቅል (Complete Grade Pack)</h2><p class="price">499 ETB <span class="period">/ አመት (Full Year)</span></p><ul class="features"><li>✓ ሁሉንም ቪዲዮዎች ያካትታል (All Video Lessons)</li><li>✓ 100% ከመስመር ውጭ ማውረድ (Full Offline Download)</li><li>✓ የፈተና ጥያቄዎች እና ማብራሪያ (Full Exam Model Qs)</li><li>✓ አጠቃላይ ማስታወሻዎች (Comprehensive Unit Notes)</li></ul><div class="note">ክፍያ ከፈጸሙ በኋላ ደረሰኙን በቴሌግራም በመላክ በደቂቃዎች ውስጥ አገልግሎቱን ያግኙ!</div></div>',
    'CBE Bank: 1000297614234 (Habtamu Yifiru)\nTelebirr: 0900297614 (Habtamu Yifiru)\nAwash Bank: 01425112345600 (Habtamu Yifiru)',
    'https://t.me/habtamuyifiru'
),
(
    'tut_motivation_01',
    'የማትሪክ ተማሪዎች የስኬት ተነሳሽነት እና የጥናት ስልት (Matric Motivation)',
    'motivation',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1523240795612-9a054b0db644?w=800&auto=format&fit=crop&q=80',
    '6 mins',
    2,
    true,
    NULL,
    NULL,
    'https://t.me/habtamuyifiru'
),
(
    'tut_offline_hub_01',
    'ያለ ኢንተርኔት (Offline Hub) ይዘቶችን የማውረድ እና የመጠቀም ዘዴ',
    'app_tutorial',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    'https://images.unsplash.com/photo-1434030216411-0b793f4b4173?w=800&auto=format&fit=crop&q=80',
    '5 mins',
    3,
    true,
    NULL,
    NULL,
    'https://t.me/habtamuyifiru'
),
(
    'tut_cheat_cards_01',
    'በፈጣን ካርዶች (Cheat Flashcards) ፈተናን በደቂቃዎች የመከለስ ዘዴ',
    'app_tutorial',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
    'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?w=800&auto=format&fit=crop&q=80',
    '3 mins',
    4,
    true,
    NULL,
    NULL,
    'https://t.me/habtamuyifiru'
)
ON CONFLICT (id) DO UPDATE SET
    title = EXCLUDED.title,
    video_type = EXCLUDED.video_type,
    video_url = EXCLUDED.video_url,
    thumbnail_url = EXCLUDED.thumbnail_url,
    price_plan_html = COALESCE(EXCLUDED.price_plan_html, public.app_tutorials.price_plan_html),
    bank_account_info = COALESCE(EXCLUDED.bank_account_info, public.app_tutorials.bank_account_info),
    telegram_admin_url = COALESCE(EXCLUDED.telegram_admin_url, public.app_tutorials.telegram_admin_url),
    updated_at = timezone('utc'::text, now());

-- ==============================================================================
-- 7. SAMPLE SEED DATA: videos (Direct MP4 Videos for Grades 9-12)
-- ==============================================================================

-- GRADE 9 VIDEOS
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, cover_image_url, video_url, thumbnail_url, duration_text, order_index, is_free)
VALUES
(
    'g9_math_u1_p1',
    9,
    'Mathematics',
    1,
    1,
    'Unit 1: Further on Sets - Part 1 (Set Operations & Subsets)',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=800&auto=format&fit=crop&q=80',
    '16 mins',
    1,
    true
),
(
    'g9_math_u1_p2',
    9,
    'Mathematics',
    1,
    2,
    'Unit 1: Further on Sets - Part 2 (Venn Diagrams & Problem Solving)',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    '18 mins',
    2,
    false
),
(
    'g9_chem_u1_p1',
    9,
    'Chemistry',
    1,
    1,
    'Unit 1: Chemistry and its Importance - Part 1 (Scope & Chemical Industry)',
    'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=800&auto=format&fit=crop&q=80',
    '14 mins',
    1,
    true
),
(
    'g9_phys_u1_p1',
    9,
    'Physics',
    1,
    1,
    'Unit 1: Physics and Human Society - Part 1 (Branches & Measurement Standards)',
    'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
    'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=800&auto=format&fit=crop&q=80',
    '15 mins',
    1,
    true
)
ON CONFLICT (id) DO UPDATE SET
    title = EXCLUDED.title,
    cover_image_url = EXCLUDED.cover_image_url,
    video_url = EXCLUDED.video_url,
    thumbnail_url = EXCLUDED.thumbnail_url,
    updated_at = timezone('utc'::text, now());

-- GRADE 10 VIDEOS
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, cover_image_url, video_url, thumbnail_url, duration_text, order_index, is_free)
VALUES
(
    'g10_math_u1_p1',
    10,
    'Mathematics',
    1,
    1,
    'Unit 1: Relations and Functions - Part 1 (Domains, Ranges & Graphs)',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    '20 mins',
    1,
    true
),
(
    'g10_chem_u1_p1',
    10,
    'Chemistry',
    1,
    1,
    'Unit 1: Chemical Reactions & Stoichiometry - Part 1 (Reaction Balancing)',
    'https://images.unsplash.com/photo-1603126857599-f6e157fa2fe6?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1603126857599-f6e157fa2fe6?w=800&auto=format&fit=crop&q=80',
    '17 mins',
    1,
    true
)
ON CONFLICT (id) DO UPDATE SET
    cover_image_url = EXCLUDED.cover_image_url,
    thumbnail_url = EXCLUDED.thumbnail_url;

-- GRADE 11 VIDEOS
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, cover_image_url, video_url, thumbnail_url, duration_text, order_index, is_free)
VALUES
(
    'g11_math_u1_p1',
    11,
    'Mathematics',
    1,
    1,
    'Unit 1: Vectors in Two Dimensions - Part 1 (Vector Algebra & Resolving)',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=800&auto=format&fit=crop&q=80',
    '22 mins',
    1,
    true
),
(
    'g11_phys_u1_p1',
    11,
    'Physics',
    1,
    1,
    'Unit 1: Physics and Measurement - Part 1 (Errors, Uncertainty & Dimensions)',
    'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=800&auto=format&fit=crop&q=80',
    '19 mins',
    1,
    true
)
ON CONFLICT (id) DO UPDATE SET
    cover_image_url = EXCLUDED.cover_image_url,
    thumbnail_url = EXCLUDED.thumbnail_url;

-- GRADE 12 VIDEOS (MATRIC PREP)
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, cover_image_url, video_url, thumbnail_url, duration_text, order_index, is_free)
VALUES
(
    'g12_math_u1_p1',
    12,
    'Mathematics',
    1,
    1,
    'Unit 1: Sequences and Series - Part 1 (Arithmetic & Geometric Progressions)',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    '25 mins',
    1,
    true
),
(
    'g12_math_u1_p2',
    12,
    'Mathematics',
    1,
    2,
    'Unit 1: Sequences and Series - Part 2 (Sigma Notation & Matric Questions)',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=800&auto=format&fit=crop&q=80',
    '28 mins',
    2,
    false
),
(
    'g12_chem_u1_p1',
    12,
    'Chemistry',
    1,
    1,
    'Unit 1: Solutions and Colloids - Part 1 (Concentration Units & Solubility)',
    'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=800&auto=format&fit=crop&q=80',
    '21 mins',
    1,
    true
)
ON CONFLICT (id) DO UPDATE SET
    cover_image_url = EXCLUDED.cover_image_url,
    thumbnail_url = EXCLUDED.thumbnail_url;

-- ==============================================================================
-- 8. USEFUL ADMINISTRATIVE SQL COMMANDS
-- ==============================================================================

-- A. Reset a student's active session (Permits student to sign in on a fresh phone)
-- UPDATE public.students SET session_token = NULL WHERE phone_number = '+251900297614';

-- B. Unlock course package for student
-- UPDATE public.students 
-- SET unlocked_packages = array_append(unlocked_packages, 'grade_12_full_package')
-- WHERE phone_number = '+251900297614';

-- C. Fetch all 'how_to_start' tutorial videos ordered
-- SELECT * FROM public.app_tutorials WHERE video_type = 'how_to_start' AND is_active = true ORDER BY order_index ASC;

-- D. Fetch Grade 12 Math videos for Unit 1
-- SELECT * FROM public.videos WHERE grade = 12 AND subject = 'Mathematics' AND unit_number = 1 ORDER BY part_number ASC;
