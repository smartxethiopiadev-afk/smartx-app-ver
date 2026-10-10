# የቪዲዮ ስርዓት ማሻሻያ እና የከመስመር ውጭ (Offline) ገጽ አደረጃጀት ዕቅድ (Implementation Plan)

ይህ ዕቅድ በቪዲዮዎች እና አጋዥ ትምህርቶች (App Tutorials)፣ በዳታቤዝ አወቃቀር (Supabase SQL)፣ በHome Page ላይ ባለው የቪዲዮ ካርድ አቀራረብ እና በOffline ገጽ ላይ በሚደረጉ ማሻሻያዎች ላይ ያተኩራል።

---

## 1. የተጠቃሚ ምርጫዎች እና መስፈርቶች ማጠቃለያ (User Requirements & Clarifications)
- **የFavorite/Like አይከን አቀማመጥ**: በ16:9 Thumbnail የላይኛው ቀኝ ጥግ (Top-right corner) ላይ ተቀምጦ ተጠቃሚዎች ቪዲዮዎችን እንዲወዱ/እንዲመርጡ ያስችላል።
- **የOffline ገጽ ታቦች**: የነበሩትን የተጨናነቁ ባተኖች በማንሳት ከላይ አናት ላይ ንፁህ **"PDF" | "Quiz" | "Video"** የሚሉ የፅሁፍ ታቦች ከአኒሜሽን መስመር (animated underline) ጋር ይሰራሉ።
- **የዳታቤዝ SQL ቅርጽ**: ለSupabase PostgreSQL ተስማሚ የሆነ የተሟላ የSchema አወቃቀር፣ አምዶች (Columns) እና የናሙና መረጃዎች (Sample Inserts) ይዘጋጃል።
- **የቪዲዮ ዓይነቶች መለያየት (Video Types)**: `tutorial` (የመተግበሪያ አጠቃቀም)፣ `motivation` (የተነሳሽነት ቪዲዮዎች)፣ `how_to_start` (እንዴት ልጀምር) እና `lesson` (የትምህርት ቪዲዮዎች) በዳታቤዝ ደረጃ በግልጽ ይለያያሉ።
- **የCover Image አያያዝ**: ለእያንዳንዱ ቪዲዮ የ16:9 Cover Page Column ተጨምሮ፣ ኦፍላይን ሲሆን ወይም ምስሉ መጫን ሳይችል ሲቀር ምንም አይነት የውሸት/ናሙና (sample) ምስል ሳያስገባ ንጹህ "ምስሉን መጫን አልተቻለም (Failed to load / Offline)" መልእክት ያሳያል።
- **የHome Page Continue Button**: የድሮው ሰማያዊ "continue explore motivation video" ባተን ተነስቶ፣ በእያንዳንዱ የቪዲዮ/ኮቨር ካርድ ሳጥን ስር ቁመቱ አጭር ወደ ጎን ሰፋ ያለ (wide compact) "ቀጥል (Continue)" ባተን ይደረጋል።

---

## 2. የስራ ክፍሎች ዝርዝር (Proposed Changes)

### Phase 1: ዳታቤዝ እና የዳታ ሞዴሎች (Database Schema & Models)
1. **`supabase_schema.sql` ማዘጋጀት/ማሻሻል**:
   - `videos` ሠንጠረዥ ላይ `video_type` (lesson, motivation, how_to_start, tutorial), `cover_image_url`, `title`, `description`, `duration_seconds`, `order_index`, `is_published` ወዘተ መዘርጋት።
   - `video_favorites` ሠንጠረዥ ለተጠቃሚዎች ተወዳጅ ቪዲዮዎች (user_id, video_id, created_at)።
   - ትክክለኛ የSupabase PostgreSQL ስክሪፕት ከRow Level Security (RLS) እና ዝርዝር የናሙና ዳታ (Sample Inserts) ጋር ማካተት።
2. **`lib/models/video_model.dart`**:
   - `videoType`, `coverImageUrl`, `isFavorite`, `description` የመሳሰሉትን አዳዲስ መስኮች ማካተት።
   - `fromJson`, `toJson` ማስተካከል።

### Phase 2: የቪዲዮ ካርድ ዲዛይን እና Home Screen (Video Card & Home Screen UI)
1. **የካርድ ዲዛይን ማሻሻል (`home_screen.dart` & `grade_video_lessons_screen.dart`)**:
   - ዘመናዊ የካርድ ድንበር (Border Radius: 16-20px)፣ ለስላሳ ጥላ (Soft Shadow) እና የጀርባ ቀለም ማስተካከል።
   - 16:9 Aspect Ratio ሽፋን (Cover thumbnail)።
   - **የFavorite/Like አይከን**: በThumbnail የላይኛው ቀኝ ጥግ ላይ ከፊል-ግልጽ (semi-transparent blur) ዳራ ባለው ክብ ላይ ማስቀመጥ።
   - ምስሉ በማይኖርበት ወይም በማይሰራበት ጊዜ (Offline / Error) ንጹህ "ምስሉን መጫን አልተቻለም" የሚል የሚያምር ባጅ እንጂ ምንም ዓይነት አላስፈላጊ Sample አለማስገባት።
   - **Continue Button**: ከካርዱ ሳጥን ስር ቁመቱ አጭር ወደ ጎን ሙሉ በሙሉ የሰፋ (Short height, wide box) "ቀጥል / ቪዲዮውን ክፈት" አዝራር ማድረግ።
2. **የድሮውን ሰማያዊ ባተን ማስወገድ**:
   - በHome Page ላይ የነበረውን የተነጠለ ሰማያዊ "continue explore motivation video" አዝራር ሙሉ በሙሉ ማስወገድ።
   - የተነሳሽነት (Motivation) እና የHow to Start ቪዲዮዎችን በየራሳቸው ክፍል ከዳታቤዝ ተለይተው እንዲመጡ ማድረግ።

### Phase 3: የከመስመር ውጭ ገጽ (Offline Screen Tabs Redesign)
1. **`lib/screens/downloads_screen.dart`**:
   - የነበሩትን ወጣ ገባ ባተኖች ማንሳት።
   - ከላይ አናት ላይ ንጹህ አግድም **Text Tab Bar** መፍጠር: `PDF` (የተቀመጡ ፒዲኤፎች) | `Quiz` (ፈተናዎች) | `Video` (የወረዱ ቪዲዮዎች)።
   - በተመረጠው ታብ ስር ለስላሳ አኒሜሽን ያለው የመስመር አመልካች (Animated Underline indicator) ማዘጋጀት።
   - የወረዱ ቪዲዮዎች ዝርዝር ውስጥ ለእያንዳንዱ ቪዲዮ 16:9 Cover Page፣ የቪዲዮ መረጃ እና ፈጣን የመክፈቻ አዝራር ማዘጋጀት።

---

## 3. የፍተሻ እና የማረጋገጫ ዕቅድ (Verification Plan)
1. **Static Analysis**: `dart analyze` በማስኬድ 0 ስህተቶች (0 errors, 0 warnings) መኖራቸውን ማረጋገጥ።
2. **UI & Feature Tests**:
   - በHome Page ላይ ሰማያዊው ባተን አለመኖሩን እና በምትኩ በካርዱ ስር ሰፊና አጭር Continue Button መኖሩን ማረጋገጥ።
   - የFavorite icon በ16:9 thumbnail የላይኛው ቀኝ ጥግ ላይ በትክክል መስራቱን ማረጋገጥ።
   - በOffline ገጽ ላይ የላይኛው "PDF / Quiz / Video" text tab ከአኒሜሽን underline ጋር ያለምንም መጣበብ መስራቱን መፈተሽ።
   - የSupabase SQL ፋይል ትክክለኛ የPostgreSQL syntax እና sample data የያዘ መሆኑን ማረጋገጥ።
