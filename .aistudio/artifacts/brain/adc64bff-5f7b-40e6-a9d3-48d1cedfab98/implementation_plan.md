# Implementation Plan: Ethio Concept Center Android SDK 36 Fix, Logo Integration, Video Subscription Paywall & UI Polish

## 1. Objectives & Overview
Based on your feedback, screenshots, and requirements, this plan addresses 7 specific areas:
1. **GitHub Actions / Android Build Fix**: Update `android/app/build.gradle` from SDK 35 to SDK 36 (`compileSdk = 36` and `targetSdk = 36`) to satisfy `androidx.browser:browser:1.9.0` and allow split APK & Play Store release builds to succeed.
2. **Logo Asset Replacement**: Replace all existing placeholder logos across launcher icons, splash screen, and in-app headers using the uploaded `assets/ethio_concept_logo_1792111073758.jpg` asset without generating any AI art.
3. **Video Unit Selection & Title Formatting**: Align video unit titles with Short Notes and Quiz formats (`Unit 1: [Unit Title]`, `Unit 2: ...`) and apply the course list design shown in the uploaded screenshot.
4. **Subscription Paywall for Unit 2+**: Keep Unit 1 free as a trial, while Unit 2 and above show locked padlock status ("Enroll to unlock") and launch the subscription upgrade modal with Telegram payment options when tapped.
5. **How to Start & App Tutorial Video Differentiation**: Separate video types (`how_to_start`, `app_tutorial`, `curriculum`, `motivation`) cleanly in queries and UI, and fix video player loading/exception handling.
6. **Offline Download Verification & Downloads Hub Redesign**: Verify genuine local storage file write before displaying "Download success", and redesign download cards to match the video tab interface (removing redundant "continue" buttons).
7. **Subject Box Cover Image Spacing & SQL Form**: Move 16:9 thumbnail covers flush to card borders with clean favorite icons and fallback loading states, followed by a complete Supabase/PostgreSQL schema script.

---

## 2. User Review Required Critical Items
- **Android SDK 36**: `compileSdk = 36` and `targetSdk = 36` will be configured in `android/app/build.gradle`.
- **Telegram Subscription Route**: Tapping locked video units will trigger `AccountUpgradeDialog` / `UpgradeTelegramModal` with grade-specific pricing and direct Telegram bot/admin verification links.
- **Logo Integration**: Existing `assets/images/app_logo.png` and launcher icon sets will be directly replaced with the uploaded circular neon logo.

---

## 3. Proposed Changes

### Android Build Configuration
- Update `android/app/build.gradle`:
  - Set `compileSdkVersion 36` (and `compileSdk = 36`).
  - Set `targetSdkVersion 36`.
  - Ensure compatibility with Kotlin JVM 17 and AGP 8+.

### Logo & Brand Assets
- Overwrite `assets/images/app_logo.png` with the uploaded high-resolution `assets/ethio_concept_logo_1792111073758.jpg`.
- Generate and update Android mipmap launcher icons (`res/mipmap-*`) and Web icons from this exact source image.

### Video Unit & Subscription Architecture
- In `lib/screens/video_unit_selection_screen.dart` and `lib/models/video_model.dart`:
  - Sync unit naming conventions with `quiz_service.dart` and `short_notes_service.dart` (`Unit 1: ...`, `Unit 2: ...`).
  - Implement unit access check: `unitNumber == 1` is unlocked/free; `unitNumber >= 2` requires subscription.
  - Render locked unit state with padlock icon, "Enroll to unlock", and tap handler that triggers `AccountUpgradeDialog.show(...)`.
  - Query database videos filtered by `grade`, `subject`, and `unit_number` with part grouping (`Part 1`, `Part 2`...).

### How-to-Start & Tutorial Video Screen Polish
- In `lib/screens/how_to_start_screen.dart` and `lib/screens/curriculum_video_player_dialog.dart`:
  - Distinguish `video_type == 'how_to_start'` vs `video_type == 'app_tutorial'`.
  - Fix the download exception by verifying URL validity and network availability before starting file write.
  - Present graceful video player initialization states with clear retry actions.

### Offline Downloads Hub UI & Integrity
- In `lib/screens/downloads_hub_screen.dart` and `lib/services/offline_manager.dart`:
  - Only fire download completion when bytes are confirmed written to disk.
  - Update video card layout in the Offline tab to mirror the active video tab card design.
  - Remove redundant "Continue" actions in favor of streamlined Play and Delete buttons.

### Subject Card Layout & Spacing
- In `lib/screens/subject_selection_screen.dart` and `lib/widgets/interactive_subject_card.dart`:
  - Adjust top and border margins so thumbnail covers fit snug to the container bounds.
  - Place favorite/bookmark toggle in the top-right corner.
  - Display "Loading Failed" or stylized educational fallback when a database cover image is unavailable.

### Database SQL Form
- Provide ready-to-run PostgreSQL/Supabase migration statements for `videos`, `video_progress`, and `subscriptions` with sample data for Grades 9-12.

---

## 4. Verification Plan
1. **Automated Unit Tests**: Run `flutter test` to ensure 100% pass across all test suites including anti-crash verification.
2. **Static Analysis**: Run `flutter analyze` to ensure zero compilation or lint errors.
3. **Android Build Verification**: Run `./gradlew checkReleaseAarMetadata` or `flutter build apk --dry-run` to confirm SDK 36 resolution.
4. **Web Preview Verification**: Compile and launch Flutter web to verify logo rendering, unit locking, and downloads hub layout.
