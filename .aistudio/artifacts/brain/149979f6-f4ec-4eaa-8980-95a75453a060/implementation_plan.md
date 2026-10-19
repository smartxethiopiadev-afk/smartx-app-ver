# Video Hub, Unit Video Playlist & Offline Downloads Modernization

A complete redesign and modernization of the video learning experience and offline downloads hub in Ethio Concept Center, replacing legacy carousel cards with the newly provided mobile UI patterns, dynamic Supabase database queries, robust thumbnail fallbacks, and a multi-tiered curriculum navigation flow.

## User Review & Critical Decisions

> [!IMPORTANT]
> The architectural directions confirmed during Phase 1 clarification have been incorporated as core requirements:
> - **Video Navigation Flow**: Grade Selection ➔ Subject Selection ➔ Unit & Video Playlist ➔ Modern Integrated Video Player.
> - **Offline Downloads Screen**: Segmented content tabs for `⚡ QUIZ`, `📄 PDF`, and `▶ VIDEO` with Grade filter chips (`All Grades`, `Grade 9`, `Grade 10`, `Grade 11`, `Grade 12`), live search, and file management cards matching the reference screenshot.
> - **Video Thumbnail Fallback**: Clean white container displaying the subject title, clean play badge, and clear status when a thumbnail is absent or network loading fails.
> - **Zero Sample Data Policy**: 100% of video titles, descriptions, unit numbers, URLs, and thumbnails are retrieved dynamically from Supabase database tables (`videos` and `app_tutorials`).

---

## 1. Overview & Core Concept

- **What It Does**: Transforms the learning experience by delivering a mobile-native video curriculum aligned with the Ethiopian national syllabus (Grades 9–12), empowering students to explore subjects, open unit video playlists with downloadable lessons, watch interactive video tutorials, and manage downloaded offline assets with granular controls.
- **Target Audience**: Ethiopian high school students (Grades 9, 10, 11, and 12) preparing for secondary education and university entrance exams, both online and in low/no-connectivity offline environments.
- **Key Value**: Replaces legacy static vector boxes with an intuitive, database-driven educational workflow with instant offline caching and a clean, modern aesthetic.

---

## 2. User Experience & Visual Design

### Key User Flows

```
[Videos Tab]
     │
     ├── Grade Selector (Grades 9, 10, 11, 12) & Featured Tutorial Guides
     │
     ▼
[Subject Selection View]
     │ (Mathematics, Physics, Chemistry, Biology, English, etc.)
     ▼
[Unit Selection & Course Detail] (IMG_20261018_052231_288.jpg)
     │ Active Video Player, Badges ("5 Units", "4.8"), "Units" vs "Description" tabs
     ▼
[Unit Video Playlist View] (IMG_20261018_052237_139.jpg)
     │ Hero Unit Card ("Grade 9 · Unit 1: The Nature of Science · 0/5 Videos")
     │ Video Lesson Cards with Number Badges ("1", "2", "3"), Durations ("08:45"),
     │ and Dual Action Buttons: [⬇ Download] & [▶ Play]
     ▼
[Offline Downloads Hub] (IMG_20261018_052233_828.jpg)
       Content Filter: [⚡ QUIZ (n)] [📄 PDF (n)] [▶ VIDEO (n)]
       Search Bar + Grade Chips: [All Grades] [Grade 9] [Grade 10] ...
       Cards with Grade/Unit tags, File size ("28.4 MB"), [🗑 Delete], [⬇ Download / Play]
```

### Visual Identity & Theme Tokens
- **Primary Hue**: Deep Academic Blue (`#1E40AF` / `#2563EB`) with soft sky accents (`#DBEAFE`, `#EFF6FF`).
- **Surface Posture**: Pure clean white surfaces (`#FFFFFF`) with ultra-fine border lines (`#E2E8F0` light mode, `#1E293B` dark mode).
- **Dark Mode**: OLED-conscious slate dark theme (`#0F172A` background, `#1E293B` surface cards, `#38BDF8` active highlights).
- **Typography Hierarchy**: Distinctive typography using Google Fonts (Inter / Poppins), clean numerical badges (`1`, `2`, `3`), and bilingual support (English & Amharic).
- **Thumbnail Handling**:
  - Valid Database Cover: Full rounded image with play button overlay and duration chip.
  - Missing/Error Image: Crisp white container (`#FFFFFF`) with subject title typography, play icon badge, and Amharic/English status indicator (`ምስል አልተገኘም / Image Loading Failed`).

---

## 3. Key Product Decisions & Trade-Offs

- **Decision 1: Modular Video Navigation Flow (Grade ➔ Subject ➔ Unit ➔ Player)**
  - *Chosen Approach*: Maintain a logical educational hierarchy where selecting a Grade displays curriculum subjects, selecting a subject reveals units with completion progress, and clicking a unit loads its video playlist.
  - *Why*: Directly matches classroom learning in Ethiopia and aligns with reference designs `IMG_20261018_052237_139.jpg` and `IMG_20261018_052231_288.jpg`.

- **Decision 2: Comprehensive Offline Hub Architecture**
  - *Chosen Approach*: Unify video, PDF note, and quiz downloads into a single tabbed controller with count badges (`QUIZ 1`, `PDF 0`, `VIDEO 1`) and live grade filtering (`IMG_20261018_052233_828.jpg`).
  - *Why*: Gives students single-tap access to all saved study materials without jumping between disparate screens.

- **Decision 3: Zero Hardcoded/Sample Content**
  - *Chosen Approach*: Stream all video courses, tutorial guides, and unit metadata from Supabase database tables (`videos` and `app_tutorials`), using `OfflineManager` for local SQLite/SharedPreferences caching.
  - *Why*: Eliminates mock data drift, guarantees real study material, and complies with user instructions.

---

## 4. Technical Architecture & System Layout

### Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        Ethio Concept Center App                             │
└──────────────────────────────────────┬──────────────────────────────────────┘
                                       │
            ┌──────────────────────────┴──────────────────────────┐
            ▼                                                     ▼
┌──────────────────────────────────────┐     ┌────────────────────────────────┐
│      Videos Navigation System        │     │     Offline Downloads Hub      │
│  (video_courses_catalog_tab.dart)    │     │     (downloads_screen.dart)    │
└──────────────────┬───────────────────┘     └────────────────┬───────────────┘
                   │                                          │
       ┌───────────┴───────────┐                              │
       ▼                       ▼                              │
┌──────────────┐       ┌───────────────┐                      │
│ Subject Grid │       │ Course Player │                      │
│   Selection  │       │ & Unit Tabs   │                      │
└──────┬───────┘       └───────┬───────┘                      │
       │                       │                              │
       ▼                       │                              ▼
┌──────────────┐               │                 ┌────────────────────────────┐
│ Unit Playlist│◄──────────────┘                 │ Type Tabs: QUIZ / PDF / VID│
│ (0/5 Videos, │                                 │ Grade Chips: All, G9-G12   │
│ Play/Download│                                 │ Offline Storage Manager    │
└──────┬───────┘                                 └────────────┬───────────────┘
       │                                                      │
       └──────────────────────────────┬───────────────────────┘
                                      ▼
                      ┌────────────────────────────────┐
                      │  Supabase + Local File Storage │
                      │  - `videos` table              │
                      │  - `app_tutorials` table       │
                      │  - Local Cache & Download files│
                      └────────────────────────────────┘
```

### Component & State Plan

1. **`lib/widgets/video_courses_catalog_tab.dart`**:
   - Strip out legacy carousel and old banner designs.
   - Implement Grade selector with active state glow.
   - Real database loader for tutorial videos (`app_tutorials`) and grade subjects (`videos`).
   - White box fallback for missing thumbnails with subject title and play badge.

2. **`lib/screens/unit_selection_screen.dart` & `lib/screens/video_unit_selection_screen.dart`**:
   - Build the "after click a unit" screen from `IMG_20261018_052237_139.jpg`:
     - Top bar with back button and brand title.
     - Top hero unit overview card: Grade badge, Unit title, Video count progress indicator (`0/5 Videos`), and science illustration.
     - Video list cards: Number badges (`1`, `2`, `3`), duration tags (`08:45`), title, subtitle, and dual action buttons: `⬇ Download` and `▶ Play`.

3. **`lib/screens/video_lesson_screen.dart`**:
   - Modern player view matching `IMG_20261018_052231_288.jpg`:
     - Native aspect-ratio video player.
     - Course title with badges (`5 Units`, `4.8 rating`).
     - "Units" and "Description" tabs with unlocked/locked unit lists.

4. **`lib/screens/downloads_screen.dart`**:
   - Modernized UI matching `IMG_20261018_052233_828.jpg`:
     - Segmented header pills (`⚡ QUIZ 1`, `📄 PDF 0`, `▶ VIDEO 1`).
     - Search input with clear filter capabilities.
     - Grade chip filters (`All Grades`, `Grade 9`, `Grade 10`, `Grade 11`, `Grade 12`).
     - Downloaded card with duration, Grade badge, Unit badge, Offline badge, file size (`28.4 MB`), and Delete/Play actions.

5. **Anti-Crash & Asset Verification**:
   - Maintain compatibility with GitHub Actions CI gates and zero fatal errors on `flutter analyze`.
