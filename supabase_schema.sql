-- ==============================================================================
-- SMART LEARN ETHIOPIAN - PRODUCTION SUPABASE DATABASE SCHEMA
-- Multi-Grade Curriculum, App Tutorials, Videos & Pure Session Token Security
-- ==============================================================================

-- 1. EXTENSIONS
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ==============================================================================
-- 2. TABLE: students (Pure Session Token & Single-Session Authentication)
-- "device id ምናምን ቀርቶል አሁን በ session file / session_token ነው"
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.students (
    phone_number TEXT PRIMARY KEY,
    full_name TEXT NOT NULL,
    grade INTEGER NOT NULL DEFAULT 9 CHECK (grade IN (9, 10, 11, 12)),
    stream TEXT CHECK (stream IN ('Natural', 'Social', 'General')),
    password_hash TEXT,
    password_salt TEXT,
    session_token TEXT, -- Authoritative active RFC-4122 UUID v4 session token (NULL when logged out)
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
-- Supports multiple units, multiple videos/parts per unit, thumbnails & offline downloads
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.videos (
    id TEXT PRIMARY KEY,
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
    part_number INTEGER NOT NULL DEFAULT 1,
    title TEXT NOT NULL,
    video_url TEXT,
    storage_path TEXT,
    thumbnail_url TEXT,
    youtube_video_id TEXT,
    duration_text TEXT NOT NULL DEFAULT '15 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_downloadable BOOLEAN NOT NULL DEFAULT true,
    is_free BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Indexes for curriculum filtering and fast query performance
CREATE INDEX IF NOT EXISTS idx_videos_grade_subject ON public.videos (grade, subject);
CREATE INDEX IF NOT EXISTS idx_videos_grade_unit ON public.videos (grade, unit_number);
CREATE INDEX IF NOT EXISTS idx_videos_order ON public.videos (grade, subject, unit_number, part_number, order_index);

-- ==============================================================================
-- 4. TABLE: app_tutorials (App Overview, "How To Start" and "Motivation" Videos)
-- Distinct from curriculum videos; drives Home Screen and App Tutorial tab
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.app_tutorials (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    video_type TEXT NOT NULL CHECK (video_type IN ('how_to_start', 'motivation', 'app_tutorial')),
    video_url TEXT,
    storage_path TEXT,
    thumbnail_url TEXT,
    youtube_video_id TEXT,
    duration_text TEXT NOT NULL DEFAULT '5 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_downloadable BOOLEAN NOT NULL DEFAULT true,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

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

-- Allow public login and registration for students
CREATE POLICY "Allow Student Registration and Login" ON public.students 
    FOR ALL USING (true) WITH CHECK (true);

-- ==============================================================================
-- 6. SAMPLE SEED DATA: app_tutorials
-- Includes "how_to_start", "motivation", and onboarding tutorials
-- ==============================================================================
INSERT INTO public.app_tutorials (id, title, video_type, video_url, thumbnail_url, youtube_video_id, duration_text, order_index, is_downloadable)
VALUES 
(
    'tut_how_to_start_01',
    'እንዴት እንደሚጀመር - የመተግበሪያው አጠቃቀም ሙሉ መመሪያ (How to Start)',
    'how_to_start',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?w=800&auto=format&fit=crop&q=80',
    'dQw4w9WgXcQ',
    '4 mins',
    1,
    true
),
(
    'tut_motivation_01',
    'የማትሪክ ተማሪዎች የስኬት ተነሳሽነት እና የጥናት ስልት (Matric Motivation)',
    'motivation',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1523240795612-9a054b0db644?w=800&auto=format&fit=crop&q=80',
    '3JZ_D3ELwOQ',
    '6 mins',
    2,
    true
),
(
    'tut_offline_hub_01',
    'ያለ ኢንተርኔት (Offline Hub) ይዘቶችን የማውረድ እና የመጠቀም ዘዴ',
    'app_tutorial',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    'https://images.unsplash.com/photo-1434030216411-0b793f4b4173?w=800&auto=format&fit=crop&q=80',
    'L_LUpnjgPso',
    '5 mins',
    3,
    true
),
(
    'tut_cheat_cards_01',
    'በፈጣን ካርዶች (Cheat Flashcards) ፈተናን በደቂቃዎች የመከለስ ዘዴ',
    'app_tutorial',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
    'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?w=800&auto=format&fit=crop&q=80',
    '2Vv-BfVoq4g',
    '3 mins',
    4,
    true
)
ON CONFLICT (id) DO UPDATE SET
    title = EXCLUDED.title,
    video_type = EXCLUDED.video_type,
    video_url = EXCLUDED.video_url,
    thumbnail_url = EXCLUDED.thumbnail_url,
    updated_at = timezone('utc'::text, now());

-- ==============================================================================
-- 7. SAMPLE SEED DATA: videos (Grade 9, 10, 11, 12 Video Lessons)
-- Multiple units with multiple video parts per unit
-- ==============================================================================

-- GRADE 9 VIDEOS
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, video_url, thumbnail_url, youtube_video_id, duration_text, order_index, is_free)
VALUES
(
    'g9_math_u1_p1',
    9,
    'Mathematics',
    1,
    1,
    'Unit 1: Further on Sets - Part 1 (Set Operations & Subsets)',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=800&auto=format&fit=crop&q=80',
    'g9math1',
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
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    'g9math2',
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
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=800&auto=format&fit=crop&q=80',
    'g9chem1',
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
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
    'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=800&auto=format&fit=crop&q=80',
    'g9phys1',
    '15 mins',
    1,
    true
)
ON CONFLICT (id) DO UPDATE SET
    title = EXCLUDED.title,
    video_url = EXCLUDED.video_url,
    thumbnail_url = EXCLUDED.thumbnail_url,
    updated_at = timezone('utc'::text, now());

-- GRADE 10 VIDEOS
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, video_url, thumbnail_url, youtube_video_id, duration_text, order_index, is_free)
VALUES
(
    'g10_math_u1_p1',
    10,
    'Mathematics',
    1,
    1,
    'Unit 1: Relations and Functions - Part 1 (Domains, Ranges & Graphs)',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    'g10math1',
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
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1603126857599-f6e157fa2fe6?w=800&auto=format&fit=crop&q=80',
    'g10chem1',
    '17 mins',
    1,
    true
)
ON CONFLICT (id) DO NOTHING;

-- GRADE 11 VIDEOS
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, video_url, thumbnail_url, youtube_video_id, duration_text, order_index, is_free)
VALUES
(
    'g11_math_u1_p1',
    11,
    'Mathematics',
    1,
    1,
    'Unit 1: Vectors in Two Dimensions - Part 1 (Vector Algebra & Resolving)',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=800&auto=format&fit=crop&q=80',
    'g11math1',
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
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?w=800&auto=format&fit=crop&q=80',
    'g11phys1',
    '19 mins',
    1,
    true
)
ON CONFLICT (id) DO NOTHING;

-- GRADE 12 VIDEOS (MATRIC PREP)
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, video_url, thumbnail_url, youtube_video_id, duration_text, order_index, is_free)
VALUES
(
    'g12_math_u1_p1',
    12,
    'Mathematics',
    1,
    1,
    'Unit 1: Sequences and Series - Part 1 (Arithmetic & Geometric Progressions)',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    'g12math1',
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
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=800&auto=format&fit=crop&q=80',
    'g12math2',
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
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    'https://images.unsplash.com/photo-1532094349884-543bc11b234d?w=800&auto=format&fit=crop&q=80',
    'g12chem1',
    '21 mins',
    1,
    true
)
ON CONFLICT (id) DO NOTHING;

-- ==============================================================================
-- 8. USEFUL ADMINISTRATIVE SQL SCRIPTS
-- ==============================================================================

-- A. Reset a student's active session (Allows student to log in on a new device)
-- UPDATE public.students SET session_token = NULL WHERE phone_number = '+251900297614';

-- B. Unlock course package for student
-- UPDATE public.students 
-- SET unlocked_packages = array_append(unlocked_packages, 'grade_12_full_package')
-- WHERE phone_number = '+251900297614';

-- C. Fetch all 'how_to_start' tutorial videos ordered
-- SELECT * FROM public.app_tutorials WHERE video_type = 'how_to_start' AND is_active = true ORDER BY order_index ASC;

-- D. Fetch Grade 12 Math videos for Unit 1
-- SELECT * FROM public.videos WHERE grade = 12 AND subject = 'Mathematics' AND unit_number = 1 ORDER BY part_number ASC;
