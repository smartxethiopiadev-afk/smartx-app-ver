# Implementation Plan: Ethio Concept Center (ኢትዮ ኮንሰፕት ሴንተር) Complete System Update

This plan outlines the architecture, code changes, and database updates requested to elevate the mobile application into a unified, robust e-learning platform.

---

## 1. Complete Rebranding to "Ethio Concept Center" (ኢትዮ ኮንሰፕት ሴንተር)
- **Objective**: Ensure 100% of the mobile application reflects the name **Ethio Concept Center** (ኢትዮ ኮንሰፕት ሴንተር).
- **Files to Update**:
  - `lib/screens/home_screen.dart` (Drawer titles, headers, branding cards, about dialogs).
  - `lib/screens/profile_screen.dart` & `account_screen.dart` (Profile header and card branding).
  - `lib/screens/splash_screen.dart` (Splash texts and badges).
  - `lib/widgets/upgrade_telegram_modal.dart` & `account_upgrade_dialog.dart`.
  - `android/app/src/main/res/values/strings.xml` (Ensure `app_name` is "Ethio Concept Center").
  - `web/manifest.json` & `web/index.html`.

---

## 2. Subject & Short Notes Automated Navigation & Stream Selector
- **Objective**:
  1. When navigating from the Home screen or Short Notes tab, **automate** the view: do not display the "Quiz vs Short Note" mode selector button again. Directly open the subject short notes/units.
  2. For **Grade 11 and Grade 12**, implement a clean **Stream Tab Switcher** (`Natural Science` vs `Social Science`) that automatically filters the subject list.
- **Clarification on the `stream` Column**:
  - In the Ethiopian educational curriculum, 9th and 10th grades follow a general syllabus.
  - In 11th and 12th grades, students branch into:
    - **`natural`** (Natural Science: Physics, Chemistry, Biology, Mathematics for Natural Science, Agriculture, ICT, English).
    - **`social`** (Social Science: Geography, History, Economics, Mathematics for Social Science, Civics, ICT, English).
    - **`common`** (Applicable to both streams, e.g. English, ICT).
- **Files to Update**:
  - `lib/screens/subject_selection_screen.dart`:
    - Add stream toggle for grades 11 and 12.
    - Conditionally hide `_buildModeSelector` when `widget.isShortNotesMode` is active.
  - `lib/screens/home_screen.dart`:
    - Pass `isShortNotesMode: true` cleanly from the Short Notes buttons.

---

## 3. Bank Account & Price Plan via Responsive HTML/CSS
- **Objective**:
  - Instead of managing a rigid SQL table with separate bank columns, the price plan and bank transfer instructions are rendered as rich, responsive HTML/CSS loaded dynamically from the `app_tutorials.price_plan_html` column (with offline fallback).
  - The UI provides copy-to-clipboard buttons for CBE, Telebirr, Awash Bank, Bank of Abyssinia, etc.
- **Sample HTML/CSS Template**:
  - Deliver a modern, dark/light responsive HTML/CSS code snippet that the admin can paste into the database.
  - Includes:
    - Package pricing tiers (All-Access, Video-Only, Short Notes & Worksheet-Only).
    - Account numbers with one-tap copy functionality.
    - Instructions on taking a screenshot receipt and sending it to the Telegram Admin.

---

## 4. Rich Account Analysis & Learning Performance Hub
- **Objective**: Transform the Account / Profile screen into an engaging, comprehensive student dashboard.
- **New Features & Metrics**:
  - **Learning Streak (የጥናት ቀናት ቅደም ተከተል)**: Daily consecutive study days with fire badge.
  - **Total Study Hours & Time Spent**: Tracked active minutes spent watching videos and reading notes.
  - **Quiz Performance Analytics**: Total quizzes taken, questions answered, and average mastery percentage (%).
  - **Curriculum Completion Bar**: Units completed per subject and grade.
  - **Offline Storage Breakdown**: Exact MBs consumed by downloaded videos vs PDF short notes, with a quick cache-cleanup button.
  - **Active Entitlements Badge**: Explicit visual badges for active packages:
    - 🟢 Full Access (All-Access: Videos + Notes + Quizzes)
    - 🔵 Video Only Access
    - 🟡 Notes & Worksheets Only Access
    - ⚪ Free Tier (Unit 1 Free)

---

## 5. Clean, Minimal Supabase SQL Schema (`supabase_schema.sql`)
- **Objective**: Update `supabase_schema.sql` to include **ONLY** the tables and columns currently used by the mobile application, eliminating legacy tables.
- **Active Tables**:
  1. `app_tutorials`:
     - Tutorial video, `price_plan_html` (HTML/CSS for pricing & bank accounts), and `telegram_admin_url`.
  2. `videos`:
     - `id`, `grade`, `subject`, `unit_number`, `part_number`, `title`, `video_url`, `thumbnail_url`, `duration_text`, `stream` (`'natural' | 'social' | 'common'`), `is_free`.
  3. `short_notes`:
     - `id`, `grade`, `subject`, `unit_number`, `title`, `stream`, `content_markdown`, `pdf_url`, `summary`.
  4. `quizzes` & `questions`:
     - Unit practice quizzes, choices, correct answers, and explanations.
  5. `user_subscriptions` & `activation_codes`:
     - Flexible activation flags: `has_all_access`, `has_video_access`, `has_pdf_access`, `expires_at`, `device_id`.
  6. `user_study_stats`:
     - Study time, streak, and quiz scores.

---

## 6. Academic Video Unit Locking & Unit Flow
- **Objective**:
  - Motivation & App Tutorial videos are **free** for all users.
  - Academic videos: **Unit 1 is 100% Free**; **Unit 2 and onwards are Locked**.
  - Tapping a subject cover banner in the Home or Videos tab opens the **Subject's Unit List** (`VideoUnitSelectionScreen`).
  - Unit 1 can be watched freely.
  - Tapping Unit 2+ opens the **Locked Unit Action Hub** (`LockedUnitPaywallDialog`) with 4 distinct options:
    1. **View Price Plan** (Renders HTML/CSS with bank info).
    2. **Login / Activate Code**.
    3. **How to Start** (Plays tutorial video).
    4. **Send Receipt** (Opens Telegram admin link).
- **Multi-Video Support**:
  - Units can contain 3–5 videos (Part 1, Part 2, Part 3, etc.).
  - If a unit has 0 videos, show a friendly **"Coming Soon" (በቅርቡ ይለቀቃል)** placeholder card displaying the Grade, Subject, and Unit metadata.

---

## 7. Smart Offline Detection vs. "Coming Soon" State
- **Objective**:
  - If the user has **no internet connection** and **no offline cached content**:
    - **DO NOT** display "Coming Soon"!
    - Instead, display a dedicated friendly **Offline Connection Card**:
      > *"እባክዎ ዳታ ወይም ዋይፋይ (Data / Wi-Fi) አብርተው እንደገና ይሞክሩ"*
      > *"Please check your internet connection and try again."*
    - Provide an interactive **"እንደገና ሞክር (Retry)"** button.
  - Apply this distinction consistently across **Videos**, **Short Notes**, and **Worksheet/Quiz** sections.

---

## Verification & Testing Plan
1. **Compilation Check**: Run `compile_applet` to ensure zero compilation or syntax errors across Flutter/Dart files.
2. **Branding Audit**: Verify all labels and strings across screens show "Ethio Concept Center".
3. **Navigation & Mode Automation Test**: Verify selecting Short Notes goes directly to notes without mode selection prompts.
4. **Stream Filtering Test**: Test Grade 11 & 12 stream switcher for Natural vs Social subjects.
5. **Locking & Paywall Test**: Verify Unit 1 is free, Unit 2+ launches paywall, and all 4 actions work smoothly.
6. **Offline State Test**: Verify offline detection displays connection card rather than "Coming Soon".
