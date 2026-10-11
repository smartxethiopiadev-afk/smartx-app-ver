-- ==============================================================================
-- ETHIO CONCEPT CENTER (ኢትዮ ፅንሰ ሀሳብ ማዕከል)
-- PRODUCTION SUPABASE / POSTGRESQL DATABASE SCHEMA (UPDATED & OPTIMIZED)
-- 
-- This schema contains ONLY the tables actively used by the Mobile Application:
-- 1. students        -> Single-device session authentication, student profiles & unlocked packages
-- 2. videos          -> Curriculum Video Lessons (3-5 video parts per unit, Unit 1 free, Unit 2+ locked)
-- 3. short_notes     -> Curriculum Short Notes, Worksheets & PDF Summaries
-- 4. app_tutorials   -> "How to Start", "Motivation" & App Overview Videos + Responsive HTML Price Plan
-- 5. quizzes         -> Interactive multiple choice exam questions & explanations
-- ==============================================================================

-- Enable standard cryptographic & UUID extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ==============================================================================
-- 1. TABLE: students (User Accounts, Authentication & Package Activations)
-- ==============================================================================
-- STREAM COLUMN EXPLANATION (የ 'stream' ዓምድ ማብራሪያ):
-- In the Ethiopian curriculum:
-- - Grades 9 and 10 students take common foundational subjects ('General').
-- - In Grades 11 and 12, students are divided into two distinct academic streams:
--     * 'Natural' -> Natural Science (Physics, Chemistry, Biology, Technical Drawing)
--     * 'Social'  -> Social Science (Economics, Geography, History, General Business)
-- In the mobile app, when Grade 11 or 12 is selected, the UI provides a Stream Tab
-- Toggle (All / Natural Science / Social Science) to display relevant subjects.
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.students (
    phone_number TEXT PRIMARY KEY,                       -- e.g. '+251911223344' or '0911223344'
    full_name TEXT NOT NULL,                             -- Student's full name
    grade INTEGER NOT NULL DEFAULT 9 CHECK (grade IN (9, 10, 11, 12)),
    stream TEXT CHECK (stream IN ('Natural', 'Social', 'General')), -- High school academic stream
    password_hash TEXT,                                  -- SHA-256 / PBKDF2 hashed password
    password_salt TEXT,                                  -- Cryptographic salt
    session_token TEXT,                                  -- RFC-4122 UUID v4 active single-device token
    is_active BOOLEAN NOT NULL DEFAULT true,             -- Account active status
    unlocked_packages TEXT[] NOT NULL DEFAULT '{}',      -- Granular unlocked feature packages array
    last_package_update TIMESTAMPTZ,
    last_login_at TIMESTAMPTZ,
    last_active_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- GRANULAR PACKAGE NAMING CONVENTION FOR 'unlocked_packages':
-- * 'grade_12_full_package'      -> Unlocks ALL Grade 12 Videos, Notes, Worksheets & Quizzes
-- * 'grade_12_video'             -> Unlocks ALL Grade 12 Video Lessons
-- * 'grade_12_pdf'               -> Unlocks ALL Grade 12 PDF Short Notes, Worksheets & Quizzes
-- * 'grade_12_mathematics_video' -> Unlocks only Grade 12 Math Videos
-- * 'grade_12_mathematics_pdf'   -> Unlocks only Grade 12 Math Short Notes & Worksheets

CREATE INDEX IF NOT EXISTS idx_students_phone ON public.students (phone_number);
CREATE INDEX IF NOT EXISTS idx_students_session_token ON public.students (session_token);
CREATE INDEX IF NOT EXISTS idx_students_grade ON public.students (grade);
CREATE INDEX IF NOT EXISTS idx_students_stream ON public.students (stream);

-- ==============================================================================
-- 2. TABLE: videos (Curriculum Video Lessons)
-- ==============================================================================
-- * Each Unit supports multiple sequential video lectures (3 to 5 video parts).
-- * Unit 1 is 100% FREE for students to preview quality.
-- * Unit 2 and higher are locked and require an activated video package.
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.videos (
    id TEXT PRIMARY KEY,                                 -- e.g. 'g12_math_u1_p1'
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,                               -- e.g. 'Mathematics', 'Physics', etc.
    unit_number INTEGER NOT NULL DEFAULT 1,             -- Unit number (1, 2, 3...)
    part_number INTEGER NOT NULL DEFAULT 1,             -- Part 1, Part 2, Part 3 (3-5 videos per unit)
    title TEXT NOT NULL,                                 -- e.g. 'Sequences & Series - Part 1'
    description TEXT,                                    -- Detailed breakdown & formulas
    cover_image_url TEXT,                                -- 16:9 Subject Cover Page banner URL
    video_url TEXT NOT NULL,                             -- Direct MP4/CDN URL for streaming & offline download
    storage_path TEXT,                                   -- Storage path if stored in Supabase Storage bucket
    thumbnail_url TEXT,                                  -- 16:9 Image thumbnail
    duration_text TEXT NOT NULL DEFAULT '18 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_downloadable BOOLEAN NOT NULL DEFAULT true,
    is_free BOOLEAN NOT NULL DEFAULT false,              -- Unit 1 = true, Unit 2+ = false
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_videos_lookup ON public.videos (grade, subject, unit_number, part_number);
CREATE INDEX IF NOT EXISTS idx_videos_order ON public.videos (grade, subject, order_index);

-- ==============================================================================
-- 3. TABLE: short_notes (PDF Short Notes, Worksheets & Curriculum Summaries)
-- ==============================================================================
-- * Can be activated independently from Video lessons.
-- * Streamed ultra-crisp via PDF viewer, with full offline download capability.
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.short_notes (
    id TEXT PRIMARY KEY,                                 -- e.g. 'g12_math_u1_note'
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
    title TEXT NOT NULL,                                 -- e.g. 'Unit 1: Sequences & Series Summary'
    pdf_url TEXT NOT NULL,                               -- Direct PDF URL (e.g. Supabase Storage / CDN)
    storage_path TEXT,
    page_count INTEGER DEFAULT 1,
    file_size_mb NUMERIC(5,2) DEFAULT 1.5,
    is_free BOOLEAN NOT NULL DEFAULT false,              -- Unit 1 free, Unit 2+ locked
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_short_notes_lookup ON public.short_notes (grade, subject, unit_number);

-- ==============================================================================
-- 4. TABLE: app_tutorials (App Overview, Motivation & Responsive HTML Price Plan)
-- ==============================================================================
-- * Always FREE for all users.
-- * Contains the embedded HTML/CSS for the Price Plan Dialog & Bank Account Info.
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.app_tutorials (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT,
    video_type TEXT NOT NULL CHECK (video_type IN ('how_to_start', 'motivation', 'app_tutorial')),
    cover_image_url TEXT,                                -- 16:9 Cover Banner URL
    video_url TEXT,                                      -- Direct MP4 video URL
    thumbnail_url TEXT,
    price_plan_html TEXT,                                -- FULL RESPONSIVE HTML+CSS PRICING TABLE & BANK INFO
    bank_account_info TEXT,                              -- Formatted bank account numbers for one-tap copy
    telegram_admin_url TEXT DEFAULT 'https://t.me/smart_x_help', -- Telegram admin contact for sending payment receipts
    duration_text TEXT NOT NULL DEFAULT '5 mins',
    order_index INTEGER NOT NULL DEFAULT 1,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_app_tutorials_type ON public.app_tutorials (video_type, order_index);

-- ==============================================================================
-- 5. TABLE: quizzes (Interactive Unit Practice Quizzes & Exam Questions)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.quizzes (
    id TEXT PRIMARY KEY,                                 -- e.g. 'q_g12_math_u1_001'
    grade INTEGER NOT NULL CHECK (grade IN (9, 10, 11, 12)),
    subject TEXT NOT NULL,
    unit_number INTEGER NOT NULL DEFAULT 1,
    question_text TEXT NOT NULL,
    options JSONB NOT NULL,                              -- e.g. ["A. Option 1", "B. Option 2", "C. Option 3", "D. Option 4"]
    correct_option_index INTEGER NOT NULL,               -- 0, 1, 2, or 3
    explanation TEXT,                                    -- Step-by-step conceptual solution
    difficulty TEXT DEFAULT 'medium' CHECK (difficulty IN ('easy', 'medium', 'hard')),
    is_free BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS idx_quizzes_lookup ON public.quizzes (grade, subject, unit_number);

-- ==============================================================================
-- 6. ROW LEVEL SECURITY (RLS) POLICIES
-- ==============================================================================
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.short_notes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.app_tutorials ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quizzes ENABLE ROW LEVEL SECURITY;

-- Allow public read access to curriculum tables & tutorials
CREATE POLICY "Public Read Videos" ON public.videos FOR SELECT USING (true);
CREATE POLICY "Public Read Short Notes" ON public.short_notes FOR SELECT USING (true);
CREATE POLICY "Public Read App Tutorials" ON public.app_tutorials FOR SELECT USING (is_active = true);
CREATE POLICY "Public Read Quizzes" ON public.quizzes FOR SELECT USING (true);

-- Allow student authentication operations
CREATE POLICY "Allow Student Registration and Login" ON public.students 
    FOR ALL USING (true) WITH CHECK (true);

-- ==============================================================================
-- 7. SEED DATA WITH SAMPLE HTML/CSS PRICING PLAN & BANK ACCOUNTS
-- ==============================================================================

-- A. "How to Start" Tutorial with Full HTML/CSS Price Plan and Bank Accounts:
INSERT INTO public.app_tutorials (
    id,
    title,
    video_type,
    video_url,
    thumbnail_url,
    duration_text,
    order_index,
    is_active,
    price_plan_html,
    bank_account_info,
    telegram_admin_url
) VALUES (
    'tut_how_to_start_01',
    'እንዴት እንደሚጀመር - የመተግበሪያው አጠቃቀም ሙሉ መመሪያ (How to Start)',
    'how_to_start',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?w=800&auto=format&fit=crop&q=80',
    '4 mins',
    1,
    true,
    '<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
  body { background: #0F172A; color: #F8FAFC; padding: 16px; line-height: 1.5; }
  .header-banner { background: linear-gradient(135deg, #0284C7, #0369A1); padding: 18px; border-radius: 16px; text-align: center; margin-bottom: 20px; box-shadow: 0 4px 15px rgba(2,132,199,0.3); }
  .header-banner h1 { font-size: 20px; font-weight: 800; color: #fff; margin-bottom: 4px; }
  .header-banner p { font-size: 13px; color: #E0F2FE; }
  
  .card-grid { display: grid; grid-template-columns: 1fr; gap: 14px; margin-bottom: 22px; }
  .plan-card { background: #1E293B; border: 1.5px solid #334155; border-radius: 16px; padding: 18px; position: relative; }
  .plan-card.featured { border-color: #10B981; background: linear-gradient(180deg, #132E27 0%, #1E293B 100%); }
  .badge { position: absolute; top: -11px; right: 16px; background: #10B981; color: #fff; font-size: 11px; font-weight: 800; padding: 3px 10px; border-radius: 12px; }
  .plan-name { font-size: 17px; font-weight: 800; color: #fff; margin-bottom: 6px; }
  .price { font-size: 24px; font-weight: 900; color: #38BDF8; margin-bottom: 12px; }
  .price span { font-size: 13px; color: #94A3B8; font-weight: 500; }
  .features { list-style: none; font-size: 13px; color: #CBD5E1; margin-bottom: 6px; }
  .features li { margin-bottom: 7px; display: flex; align-items: center; }
  .features li::before { content: "✓"; color: #10B981; font-weight: 900; margin-right: 8px; }
  
  .bank-section { background: #1E293B; border: 1px solid #334155; border-radius: 16px; padding: 18px; margin-bottom: 18px; }
  .bank-section h3 { font-size: 15px; font-weight: 800; color: #F59E0B; margin-bottom: 12px; display: flex; align-items: center; gap: 6px; }
  .bank-row { background: #0F172A; border: 1px solid #334155; border-radius: 12px; padding: 12px; margin-bottom: 10px; }
  .bank-title { font-size: 13px; font-weight: 700; color: #E2E8F0; }
  .bank-acc { font-size: 15px; font-weight: 900; color: #38BDF8; letter-spacing: 0.5px; margin-top: 3px; }
  .bank-name { font-size: 12px; color: #94A3B8; margin-top: 2px; }
  
  .instructions { background: rgba(56,189,248,0.1); border: 1px solid rgba(56,189,248,0.25); border-radius: 14px; padding: 14px; font-size: 12.5px; color: #BAE6FD; }
  .instructions ol { padding-left: 20px; }
  .instructions li { margin-bottom: 6px; }
</style>
</head>
<body>
  <div class="header-banner">
    <h1>Ethio Concept Center • የክፍያ እቅዶች</h1>
    <p>የማትሪክ እና የከፍተኛ ውጤት ማረጋገጫ የትምህርት ጥቅሎች</p>
  </div>

  <div class="card-grid">
    <div class="plan-card">
      <div class="plan-name">1. የቪዲዮ ትምህርት ጥቅል (Video Only)</div>
      <div class="price">299 ETB <span>/ አመት (Full Year)</span></div>
      <ul class="features">
        <li>ሁሉንም የክፍል የቪዲዮ ክፍሎች በሙሉ ማየት</li>
        <li>100% ከመስመር ውጭ (Offline) ማውረድ</li>
        <li>ቀላል የአስተማሪዎች ማብራሪያ</li>
      </ul>
    </div>

    <div class="plan-card">
      <div class="plan-name">2. ኖቶች እና ፈተናዎች (PDF & Quizzes Only)</div>
      <div class="price">250 ETB <span>/ አመት (Full Year)</span></div>
      <ul class="features">
        <li>የሁሉም ምዕራፎች አጭር ማጠቃለያ ኖቶች (Short Notes)</li>
        <li>የሞዴል ፈተናዎች እና የልምምድ ጥያቄዎች (Quizzes)</li>
        <li>ከመስመር ውጭ ወደ ስልክ ማውረድ</li>
      </ul>
    </div>

    <div class="plan-card featured">
      <div class="badge">🔥 COMPLETE VIP</div>
      <div class="plan-name">3. ሙሉ የትምህርት ጥቅል (Complete VIP Bundle)</div>
      <div class="price">499 ETB <span>/ አመት (Full Year)</span></div>
      <ul class="features">
        <li>ሁሉንም የቪዲዮ ትምህርቶች (Videos)</li>
        <li>ሁሉንም ኖቶች እና ወርክሺቶች (PDF & Worksheets)</li>
        <li>ሁሉንም የፈተና ጥያቄዎች እና ማብራሪያዎች (Quizzes)</li>
        <li>ቀጥታ የአስተማሪዎች ድጋፍ በቴሌግራም</li>
      </ul>
    </div>
  </div>

  <div class="bank-section">
    <h3>🏦 የባንክ ሂሳብ ቁጥሮች (Bank Accounts)</h3>
    <div class="bank-row">
      <div class="bank-title">የኢትዮጵያ ንግድ ባንክ (CBE)</div>
      <div class="bank-acc">1000297614234</div>
      <div class="bank-name">ስም፡ Habtamu Yifiru</div>
    </div>
    <div class="bank-row">
      <div class="bank-title">ቴሌብር (Telebirr)</div>
      <div class="bank-acc">0900297614</div>
      <div class="bank-name">ስም፡ Habtamu Yifiru</div>
    </div>
    <div class="bank-row">
      <div class="bank-title">አዋሽ ባንክ (Awash Bank)</div>
      <div class="bank-acc">01425112345600</div>
      <div class="bank-name">ስም፡ Habtamu Yifiru</div>
    </div>
  </div>

  <div class="instructions">
    <strong>📌 አገልግሎቱን ለማስጀመር ቅደም ተከተል፡</strong>
    <ol>
      <li>ከላይ ከተዘረዘሩት የባንክ ሂሳቦች በአንዱ ክፍያ ይፈጽሙ።</li>
      <li>የከፈሉበትን ደረሰኝ (Screenshot / Receipt) በቴሌግራም ለአድሚናችን ይላኩ።</li>
      <li>በ 5-15 ደቂቃዎች ውስጥ የመክፈቻ ኮድ (Activation Code) ተቀብለው ትምህርትዎን ይጀምሩ!</li>
    </ol>
  </div>
</body>
</html>',
    'CBE Bank: 1000297614234 (Habtamu Yifiru)
Telebirr: 0900297614 (Habtamu Yifiru)
Awash Bank: 01425112345600 (Habtamu Yifiru)',
    'https://t.me/smart_x_help'
) ON CONFLICT (id) DO UPDATE SET
    title = EXCLUDED.title,
    video_url = EXCLUDED.video_url,
    price_plan_html = EXCLUDED.price_plan_html,
    bank_account_info = EXCLUDED.bank_account_info,
    telegram_admin_url = EXCLUDED.telegram_admin_url,
    updated_at = timezone('utc'::text, now());

-- B. Motivational Video:
INSERT INTO public.app_tutorials (
    id,
    title,
    video_type,
    video_url,
    thumbnail_url,
    duration_text,
    order_index,
    is_active,
    telegram_admin_url
) VALUES (
    'tut_motivation_01',
    'የማትሪክ ተማሪዎች የስኬት ተነሳሽነት እና የጥናት ስልት (Matric Motivation)',
    'motivation',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1523240795612-9a054b0db644?w=800&auto=format&fit=crop&q=80',
    '6 mins',
    2,
    true,
    'https://t.me/smart_x_help'
) ON CONFLICT (id) DO UPDATE SET
    title = EXCLUDED.title,
    video_url = EXCLUDED.video_url,
    updated_at = timezone('utc'::text, now());

-- ==============================================================================
-- 8. SAMPLE SEED DATA: Multiple Video Parts Per Unit (Grade 12 Math Sample)
-- Unit 1 Part 1 & Part 2 are FREE, Unit 2+ are LOCKED
-- ==============================================================================
INSERT INTO public.videos (id, grade, subject, unit_number, part_number, title, cover_image_url, video_url, thumbnail_url, duration_text, order_index, is_free)
VALUES
(
    'g12_math_u1_p1',
    12,
    'Mathematics',
    1,
    1,
    'Unit 1: Sequences and Series - Part 1 (Arithmetic Progressions)',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    '22 mins',
    1,
    true
),
(
    'g12_math_u1_p2',
    12,
    'Mathematics',
    1,
    2,
    'Unit 1: Sequences and Series - Part 2 (Geometric Progressions & Limits)',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    '25 mins',
    2,
    true
),
(
    'g12_math_u1_p3',
    12,
    'Mathematics',
    1,
    3,
    'Unit 1: Sequences and Series - Part 3 (Sigma Notation & Matric Questions)',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
    'https://images.unsplash.com/photo-1509228468518-180dd4864904?w=800&auto=format&fit=crop&q=80',
    '28 mins',
    3,
    true
),
(
    'g12_math_u2_p1',
    12,
    'Mathematics',
    2,
    1,
    'Unit 2: Introduction to Calculus - Part 1 (Limits of Functions)',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=1200&auto=format&fit=crop&q=85',
    'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
    'https://images.unsplash.com/photo-1635070041078-e363dbe005cb?w=800&auto=format&fit=crop&q=80',
    '26 mins',
    1,
    false -- LOCKED (Requires Subscription)
)
ON CONFLICT (id) DO UPDATE SET
    title = EXCLUDED.title,
    video_url = EXCLUDED.video_url,
    cover_image_url = EXCLUDED.cover_image_url,
    thumbnail_url = EXCLUDED.thumbnail_url,
    is_free = EXCLUDED.is_free,
    updated_at = timezone('utc'::text, now());

-- ==============================================================================
-- 9. SAMPLE SEED DATA: Short Notes (PDFs)
-- ==============================================================================
INSERT INTO public.short_notes (id, grade, subject, unit_number, title, pdf_url, page_count, is_free)
VALUES
(
    'g12_math_u1_note',
    12,
    'Mathematics',
    1,
    'Unit 1: Sequences & Series - High Yield Summary',
    'https://raw.githubusercontent.com/mozilla/pdf.js/ba2edeae/web/compressed.tracemonkey-pldi-09.pdf',
    14,
    true
),
(
    'g12_math_u2_note',
    12,
    'Mathematics',
    2,
    'Unit 2: Introduction to Calculus - High Yield Summary',
    'https://raw.githubusercontent.com/mozilla/pdf.js/ba2edeae/web/compressed.tracemonkey-pldi-09.pdf',
    18,
    false -- LOCKED (Requires Subscription)
)
ON CONFLICT (id) DO UPDATE SET
    title = EXCLUDED.title,
    pdf_url = EXCLUDED.pdf_url,
    is_free = EXCLUDED.is_free,
    updated_at = timezone('utc'::text, now());
