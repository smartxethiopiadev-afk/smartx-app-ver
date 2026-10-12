-- ============================================================================
-- ETHIO CONCEPT CENTER - DYNAMIC HTML & CSS PRICE PLAN SQL TEMPLATE
-- ============================================================================
-- The mobile app dynamically parses and displays the HTML and CSS stored in
-- the `price_plan_html` column of the `app_tutorials` table.
--
-- Features supported by the app's HTML/CSS renderer:
-- 1. Custom button background and border-radius (`border-radius: 16px`, `background: ...`)
-- 2. Modern gradient banners and clean headers (`<h1>`, `<h2>`)
-- 3. Featured cards with glowing borders and badges (`<div class="plan-card featured">`)
-- 4. Dynamic price values (`<div class="price">`)
-- 5. Bullet checkmarks (`<li>✓ ...</li>`)
-- 6. Copyable official bank accounts (`bank_account_info`)
-- 7. Direct Telegram administrator link (`telegram_admin_url`)
-- ============================================================================

-- OPTION 1: Update existing tutorial row with your custom HTML/CSS Price Plan
UPDATE public.app_tutorials
SET 
  price_plan_html = '<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  .header-banner {
    background: linear-gradient(135deg, #0284C7, #0369A1);
    padding: 16px;
    border-radius: 16px;
    text-align: center;
    margin-bottom: 16px;
  }
  .header-banner h1 {
    font-size: 18px;
    font-weight: 800;
    color: #ffffff;
  }
  .card-grid {
    display: grid;
    grid-template-columns: 1fr;
    gap: 14px;
  }
  .plan-card {
    background: #1E293B;
    border: 1.5px solid #334155;
    border-radius: 16px;
    padding: 18px;
    position: relative;
  }
  .plan-card.featured {
    border-color: #10B981;
    background: #0F2B20;
    box-shadow: 0 4px 14px rgba(16, 185, 129, 0.2);
  }
  .badge {
    background: #10B981;
    color: #ffffff;
    font-size: 11px;
    font-weight: 800;
    padding: 4px 10px;
    border-radius: 8px;
    display: inline-block;
    margin-bottom: 8px;
  }
  .plan-name {
    font-size: 16px;
    font-weight: 800;
    color: #ffffff;
    margin-bottom: 6px;
  }
  .price {
    font-size: 24px;
    font-weight: 900;
    color: #0284C7;
    margin-bottom: 10px;
  }
  .features {
    list-style: none;
    font-size: 13px;
    color: #CBD5E1;
    margin-bottom: 14px;
  }
  .features li {
    margin-bottom: 8px;
    display: flex;
    align-items: center;
  }
  .action-btn {
    display: block;
    width: 100%;
    text-align: center;
    background: #0284C7;
    color: #ffffff;
    padding: 12px 18px;
    border-radius: 14px;
    font-weight: 800;
    font-size: 14px;
    text-decoration: none;
  }
</style>
</head>
<body>
  <div class="header-banner">
    <h1>Ethio Concept Center • የትምህርት ጥቅሎች</h1>
  </div>
  <div class="card-grid">
    <div class="plan-card featured">
      <div class="badge">🔥 የተማሪዎች ተመራጭ ጥቅል</div>
      <div class="plan-name">ሙሉ የትምህርት ጥቅል (Complete Grade Pack)</div>
      <div class="price">ተመጣጣኝ ክፍያ</div>
      <ul class="features">
        <li>✓ ሁሉንም የቪዲዮ ክፍሎች ያካትታል (All Video Lessons)</li>
        <li>✓ 100% ከመስመር ውጭ ማውረድ (Full Offline Download)</li>
        <li>✓ የፈተና ጥያቄዎች እና ማብራሪያ (Full Exam Model Qs)</li>
        <li>✓ አጠቃላይ ማጠቃለያ ኖቶች (Comprehensive Unit Notes)</li>
      </ul>
      <a href="https://t.me/habtamuyifiru" class="action-btn">ጥቅሉን አሁኑኑ ያስጀምሩ</a>
    </div>
  </div>
</body>
</html>',
  bank_account_info = 'CBE Bank: 1000297614234 (Habtamu Yifiru)
Telebirr: 0900297614 (Habtamu Yifiru)
Awash Bank: 01425112345600 (Habtamu Yifiru)',
  telegram_admin_url = 'https://t.me/habtamuyifiru'
WHERE video_type = 'how_to_start' OR id = 'tut_how_to_start_01';

-- OPTION 2: Insert a new tutorial row if not already present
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
    '<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  .header-banner { background: linear-gradient(135deg, #0284C7, #0369A1); padding: 16px; border-radius: 16px; text-align: center; margin-bottom: 16px; }
  .header-banner h1 { font-size: 18px; font-weight: 800; color: #ffffff; }
  .card-grid { display: grid; grid-template-columns: 1fr; gap: 14px; }
  .plan-card { background: #1E293B; border: 1.5px solid #334155; border-radius: 16px; padding: 18px; position: relative; }
  .plan-card.featured { border-color: #10B981; background: #0F2B20; }
  .badge { background: #10B981; color: #ffffff; font-size: 11px; font-weight: 800; padding: 3px 10px; border-radius: 8px; display: inline-block; margin-bottom: 8px; }
  .plan-name { font-size: 16px; font-weight: 800; color: #ffffff; margin-bottom: 6px; }
  .price { font-size: 24px; font-weight: 900; color: #0284C7; margin-bottom: 10px; }
  .features { list-style: none; font-size: 12.5px; color: #CBD5E1; }
  .features li { margin-bottom: 6px; }
</style>
</head>
<body>
  <div class="header-banner">
    <h1>Ethio Concept Center • የትምህርት ጥቅሎች</h1>
  </div>
  <div class="card-grid">
    <div class="plan-card featured">
      <div class="badge">🔥 የተማሪዎች ተመራጭ ጥቅል</div>
      <div class="plan-name">ሙሉ የትምህርት ጥቅል (Complete Grade Pack)</div>
      <div class="price">ተመጣጣኝ ክፍያ</div>
      <ul class="features">
        <li>✓ ሁሉንም የቪዲዮ ክፍሎች ያካትታል (All Video Lessons)</li>
        <li>✓ 100% ከመስመር ውጭ ማውረድ (Full Offline Download)</li>
        <li>✓ የፈተና ጥያቄዎች እና ማብራሪያ (Full Exam Model Qs)</li>
        <li>✓ አጠቃላይ ማጠቃለያ ኖቶች (Comprehensive Unit Notes)</li>
      </ul>
    </div>
  </div>
</body>
</html>',
    'CBE Bank: 1000297614234 (Habtamu Yifiru)
Telebirr: 0900297614 (Habtamu Yifiru)
Awash Bank: 01425112345600 (Habtamu Yifiru)',
    'https://t.me/habtamuyifiru'
) ON CONFLICT (id) DO UPDATE SET 
    price_plan_html = EXCLUDED.price_plan_html,
    bank_account_info = EXCLUDED.bank_account_info,
    telegram_admin_url = EXCLUDED.telegram_admin_url;
