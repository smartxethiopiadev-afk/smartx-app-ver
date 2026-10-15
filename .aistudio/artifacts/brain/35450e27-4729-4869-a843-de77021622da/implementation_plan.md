# የቪዲዮ ክፍል እና የመተግበሪያ ማሻሻያ እቅድ (ተጠናቋል - Completed)

ይህ የትግበራ እቅድ በተጠቃሚው ጥያቄ እና ማብራሪያዎች መሰረት የተዘጋጀ ሲሆን፣ በቪዲዮ ታብ እና በሆም ፔጅ ላይ የተጠየቁትን ሁሉንም ንድፍ እና አሰራር ማሻሻያዎች 100% ተጠናቀዋል።

---

## 1. የተጠቃሚ ምርጫዎች እና መስፈርቶች (Requirements & User Confirmations)

1. **የቪዲዮ ማጫወቻ እና የትምህርት ክፍሎች ገጽ (Redesigned Video Lesson Screen)**:
   - የነበረው አሮጌ የቪዲዮ ፓርት (video part) ዝርዝር 100% ይነሳል።
   - በተጠቃሚው ምርጫ መሰረት በስክሪንሾቱ መሰረት የሰራ ቪዲዮ ማጫወቻ (In-app custom player with full controls) እና የተደራጁ የትምህርት ክፍሎች (Units & Topics) ይቀመጣሉ።
   - የተቆለፉ ዩኒቶች (ምሳሌ፡ Unit 2 "Enroll to Unlock") ሲነኩ የደንበኝነት ምዝገባ እና የቴሌግራም አክቲቬሽን መስኮት (Subscription & Telegram activation modal) በቀጥታ ይከፈታል።

2. **የሆም ፔጅ የቪዲዮ ሽፋን ካርድ መጠን (Card Dimensions Adjustment)**:
   - የቪዲዮ ካርድ ቁመት (Height) ከታች ወደ ላይ በ **10% ይቀንሳል** (ተመጣጣኝ እና ውብ እንዲሆን)።
   - የቪዲዮ ካርድ ስፋት (Width) ወደ ጎን በ **8% ይጨምራል** (በስክሪኑ ላይ ምቹ ሽፋን እንዲኖረው)።

3. **የናሙና መረጃዎችን ማስወገድ (Remove All Sample/Mock Data)**:
   - የውሸት / ናሙና የሆኑ Like, Favorite, Comment ቁጥሮች ሙሉ በሙሉ ይወገዳሉ።
   - በዳታቤዝ ውስጥ የሌሉ የናሙና አፕ ቱቶሪያል ርዕሶች እና ማብራሪያዎች (sample app tutorial titles & descriptions) ይወገዳሉ። ሁሉም ዳታ ከእውነተኛው የዳታቤዝ መዝገብ ብቻ ይቀርባል።

4. **ኦፍላይን እና ባዶ ዳታ ሲሆን የሚታይ ሳጥን (Offline / Empty State)**:
   - በዳታቤዝ ላይ ዳታ በማይኖርበት ጊዜ ወይም ኢንተርኔት በሌለበት ሰዓት ምንም አይነት የናሙና ፅሁፍ ሳያሳይ ንጹህ ሳጥን ሆኖ **"የበይነመረብ ግንኙነትዎን ያረጋግጡ (Connect your internet)"** የሚል ውብ መልእክት ብቻ ያሳያል።

5. **የቪዲዮ ታብ Explore Grade ፖፕ-አፕን ማስቀረት (Direct Grade Navigation)**:
   - በቪዲዮ ታብ ላይ የGrade ሳጥን ሲነካ ይወጣ የነበረው የ"All Grade 9... pop up" ሙሉ በሙሉ ይወገዳል።
   - ሳጥኑ ሲነካ በቀጥታ ለተመረጠው ክፍል የትምህርት መምረጫ ገጽ (Subject selection page) ያለምንም መዘግየት ይከፈታል።

6. **ፈጣን እና ቋሚ Cache (Persistent Offline Caching)**:
   - አንዴ የተከፈተ የትምህርት ዝርዝር፣ ቪዲዮ መረጃ እና ሽፋኖች በሙሉ በቋሚ Local Cache (SharedPreferences / SQLite / Local Storage) ይቀመጣሉ፤ ተጠቃሚው ያለ ኢንተርኔት በከፈተ ቁጥር ቅጽበታዊ (0-millisecond) ምላሽ ይሰጣል።

---

## 2. የስራ ክፍሎች እና የሚስተካከሉ ፋይሎች (Proposed Changes)

### Phase 1: የቪዲዮ ታብ Explore Grade እና የዳሰሳ ፍሰት (Navigation & Direct Grade Selection)
- **`lib/widgets/video_courses_catalog_tab.dart`**:
  - `_showExploreCoursesSearchSheet` ወይም የሚከፈተውን የGrade ፖፕ-አፕ ማስቀረት።
  - የGrade 9፣ 10፣ 11፣ 12 ሳጥኖች ሲነኩ በቀጥታ `VideoSubjectSelectionScreen(grade: X)` እንዲከፈት ማድረግ።
  - የካርዶች ስፋት በ8% እንዲጨምር እና ቁመቱ በ10% እንዲቀንስ ማስተካከል።

### Phase 2: የሆም ፔጅ ቪዲዮ ካርድ ልኬቶች እና ናሙና ዳታ ማስወገድ (Home Page Cover & Sample Cleanup)
- **`lib/screens/home_screen.dart`**:
  - በሆም ፔጅ ላይ ያሉት የቪዲዮ ካርዶች ቁመት በ10% መቀነስ፣ ጎኑን በ8% ማስፋት።
  - የነበሩ ናሙና Like፣ Favorites እና የMock ቱቶሪያል ፅሁፎችን ማስወገድ።
  - ዳታ ከዳታቤዝ ሳይገኝ ሲቀር ወይም ኦፍላይን ሲሆን ንጹህ **"Connect your internet"** ሳጥን ማሳየት።

### Phase 3: የቪዲዮ ትምህርት ገጽን በአዲስ ስታይል መቀየር (Redesign Video Lesson Screen 100%)
- **`lib/screens/video_lesson_screen.dart`**:
  - የድሮውን የተዝረከረከ የቪዲዮ ፓርት አቀራረብ 100% ማስወገድ።
  - በስክሪንሾቱ መሰረት ዘመናዊ እና የተስተካከለ ማጫወቻ (Top In-app Player with clean progress bar, play/pause, time, full screen)።
  - ከማጫወቻው ስር: ንጹህ የርዕስ ክፍል፣ የክፍል እና የዩኒት መረጃ፣ የአስተማሪ ስም።
  - የዩኒቶች እና የትምህርት ክፍሎች ዝርዝር (Lesson breakdown & parts list) በቅደም ተከተል መቀመጥ።
  - የተቆለፉ ክፍሎች (Unit 2+) ሲነኩ ወደ ደንበኝነት ምዝገባ እና ቴሌግራም አክቲቬሽን የሚወስደውን ሞዳል መክፈት።

### Phase 4: ቋሚ የዳታ Cache እና ኦፍላይን ማስተናገጃ (Persistent Caching & Offline State)
- **`lib/services/video_cache_service.dart` & `lib/services/video_service.dart`**:
  - የተጫኑ ቪዲዮዎች፣ የትምህርት አይነቶች እና ቱቶሪያሎች በሙሉ Local Cache ውስጥ እንዲቀመጡ ማድረግ።
  - ኦፍላይን ሲሆን ወዲያውኑ ከCache ማንበብ፤ Cache ባዶ ከሆነ ውብ "Connect your internet" ሳጥን ማሳየት።

---

## 3. የፍተሻ እና ማረጋገጫ እቅድ (Verification Plan)

1. **Compilation Check**:
   - `compile_applet` በማስኬድ አፕሊኬሽኑ ያለምንም ስህተት መገንባቱን ማረጋገጥ።
2. **Interactive UI Verification**:
   - በቪዲዮ ታብ ላይ Grade 9 ሲነካ ምንም ፖፕ-አፕ ሳይመጣ ቀጥታ Subject Selection ገጽ መከፈቱን መፈተሽ።
   - የቪዲዮ ካርዶች ቁመታቸው በ10% ማነሱን እና ስፋታቸው በ8% መስፋቱን ማረጋገጥ።
   - ናሙና Like እና የውሸት መረጃዎች አለመኖራቸውን፣ ኦፍላይን ሲሆን ንጹህ ሳጥን መምጣቱን ማረጋገጥ።
   - የቪዲዮ ገጽ ዲዛይኑ በአዲሱ ስታይል 100% መተካቱን እና ማጫወቻው በትክክል መስራቱን ማረጋገጥ።
