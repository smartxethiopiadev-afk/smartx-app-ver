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

-- ============================================================================
-- 5. Verification Query
-- ============================================================================
SELECT id, grade, title, is_active, updated_at FROM public.price_plans;
