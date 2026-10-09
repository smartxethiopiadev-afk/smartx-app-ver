# Dedicated How to Start Tutorial Screen & Dynamic 16:9 Video Architecture

Comprehensive architectural plan to transition from the popup dialog to a standalone, full-featured **How to Start (እንዴት ልጀምር?)** video screen, separate **Motivation** and **Tutorial** videos into distinct Home screen sections, implement 16:9 editorial cover cards with zero intrusive play-icons, and establish robust offline thumbnail caching.

---

## User Review & Critical Decisions

> [!IMPORTANT]
> The following user preferences were confirmed during the interactive clarification phase:
> - **Dedicated Screen Navigation**: Tapping "How to Start" navigates directly to a full standalone screen (`HowToStartScreen`) rather than opening an in-place pop-up modal.
> - **Dual Home Screen Sections**: "How to Start" guides and "Motivation" (የትምህርት ተነሳሽነት) videos will be cleanly separated into distinct sections with dedicated headers and custom 16:9 cover cards.
> - **Cover Card Presentation**: The Home screen cards function as editorial cover cards (16:9 aspect ratio, background gradients, shadow, radius, margins) with no intrusive raw play icons on top of the art. Instead, a prominent "ቀጥል / Continue" button smoothly routes students to the player screen.
> - **Offline Resilience & Caching**: 3–5 sample thumbnails and database metadata (title, description, duration) are pre-cached locally so the layout stays locked and visually rich offline, immediately updating to Supabase thumbnails upon connection.
> - **Pure Flutter / Dart & GitHub Actions**: All development adheres strictly to Dart and Flutter best practices, leaving actual release builds to GitHub Actions CI/CD workflows.

---

## 1. Overview & Core Concept

- **What It Does**: Upgrades Smart Learn Ethiopian's video onboarding architecture. Students can open a dedicated tutorial experience with portrait and landscape orientation support, speed controls, quality indicators, and complete lesson descriptions. On the Home page, students can browse categorized tutorial and motivational content with zero layout shifts whether online or offline.
- **Target Audience / Persona**: Ethiopian high school students (Grades 9–12) who need clear, distraction-free app guidance and academic inspiration, often in bandwidth-constrained or intermittent offline environments.
- **Key Value**: Eliminates modal clipping and playback restrictions by moving to a dedicated screen; ensures 100% offline layout stability and distinct separation between app usage tutorials and motivational study content.

---

## 2. User Experience & Visual Design

### Key User Flows

1. **Home Screen Scanning**:
   - The student scrolls past the Grade Selector to find two dedicated video sections:
     - **Section A: የመተግበሪያ አጠቃቀም መመሪያዎች (How to Start Guides)**
     - **Section B: የትምህርት ተነሳሽነት እና ሞራል (Study Motivation)**
   - Each section renders 16:9 ratio editorial cover cards with smooth margins, rounded corners (`16px`), subtle elevation, and cached artwork. No raw play icon obscures the cover art.
   - A prominent **"ቀጥል / Continue"** banner invites the student to enter the full learning video room.

2. **Dedicated Tutorial Screen Transition**:
   - Tapping either the cover card or the "ቀጥል (Continue)" button triggers an animated page transition to `HowToStartScreen`.
   - The screen features a full-width video player supporting both portrait and auto-rotating/toggleable landscape modes.
   - Below the video player:
     - Primary Video Title (`Plus Jakarta Sans` / Ethiopic display typography).
     - Category badge (e.g., `የመተግበሪያ አጠቃቀም` vs `ተነሳሽነት`).
     - Duration, published date, and offline status.
     - Expandable Rich Description with chapter cues and step-by-step guidance.
     - Action bar: Offline Download button with real-time percentage progress, Share, and Auto-Replay toggle.
     - "ተዛማጅ መመሪያዎች (Related Guides)" carousel with 3–5 curated tutorial cards.

3. **Offline Mode Experience**:
   - When opened with cellular data / Wi-Fi off, the 16:9 cover card maintains its exact footprint (`AspectRatio(aspectRatio: 16 / 9)`).
   - Rendered using cached Supabase metadata and local asset fallbacks: subject gradients, Amharic typography, and stored titles.
   - Once internet connectivity is detected, cached network images load seamlessly over the placeholders without layout shift.

### Visual Identity & Theme Tokens

- **Aspect Ratio**: Strict `16:9` (`AspectRatio(aspectRatio: 16 / 9)`) across all preview cards and the primary video viewport.
- **Palette**:
  - Primary Brand Accent: Deep Cyan / Sky Blue (`#0284C7`, `#0369A1`).
  - Motivation Accent: Rich Purple / Indigo (`#7C3AED`, `#6366F1`).
  - Card Surfaces: Pure White (`#FFFFFF`) in light mode; Slate Surface (`#1E293B`, `#0F172A`) in dark mode with `#334155` hairline borders.
  - Text Hierarchy: Primary title (`#0F172A` / `#F8FAFC`, 16px w800), Secondary description (`#64748B` / `#94A3B8`, 13px w500).
- **Zero-Slop Rule**: Unboxed metadata text (`· 15 ደቂቃ · ከመስመር ውጭ`), no decorative blinking dots, no mock code comments, and no badge sandwich on top of cards.

---

## 3. Key Product Decisions & Trade-Offs

### Decision 1: Standalone Screen vs. In-Place Dialog
- **Chosen Approach**: Build `HowToStartScreen` as an autonomous `StatefulWidget` pushed via `Navigator.push`.
- **Why**: Modal dialogs suffer from keyboard clipping, orientation lock conflicts, and truncated descriptions on smaller Android screens. A standalone screen allows full device rotation (portrait $\leftrightarrow$ landscape), hardware acceleration, and uncluttered reading space for detailed tutorials.
- **Alternatives Considered**: In-place inline expanding player (clutters the Home screen feed and causes stutter during scroll).

### Decision 2: Distinct Data Modeling for Tutorial vs Motivation
- **Chosen Approach**: Strict discrimination in `VideoModel` via `videoType` enum/string values: `'how_to_start'` and `'motivation'`.
- **Why**: Prevents accidental mixing of app onboarding tutorials with subject study motivation videos, both in Supabase queries and in local cache filters.
- **Alternatives Considered**: Merging them into a single list with a toggle (less direct for students searching specifically for "እንዴት ልጀምር").

### Decision 3: Editorial Cover Card vs. Traditional Thumbnail with Play Button
- **Chosen Approach**: Editorial cover card with 16:9 ratio, styled background, title, and descriptive kicker, navigated via card tap or a dedicated "ቀጥል / Continue" button.
- **Why**: Directly matches the user's specification ("የ video icon አይኖረውም ይህ cover page አይነት ነው cover ያርገው በትክክል ከዛ እዚው page ላይም አይታይም ወደ ሌላ page ነው ወስዶ የሚያሳየው"). Prevents accidental immediate audio playback on the home feed and treats tutorial materials with high editorial value.

---

## 4. Technical Architecture & Data Strategy

```
┌────────────────────────────────────────────────────────────────────────┐
│                        HOME SCREEN (Feed View)                         │
│                                                                        │
│  ┌─────────────────────────────────┐ ┌───────────────────────────────┐ │
│  │ 1. HOW TO START SECTION         │ │ 2. MOTIVATION SECTION         │ │
│  │ • Title & Amharic Subtitle      │ │ • Title & Amharic Subtitle    │ │
│  │ • 16:9 Editorial Cover Card     │ │ • 16:9 Editorial Cover Card   │ │
│  │ • No In-Feed Video Icon         │ │ • No In-Feed Video Icon       │ │
│  │ • Continue / "ቀጥል" Action      │ │ • Continue / "ቀጥል" Action    │ │
│  └────────────────┬────────────────┘ └───────────────┬───────────────┘ │
└───────────────────┼──────────────────────────────────┼─────────────────┘
                    │                                  │
                    ▼ Tap Card / Tap Continue          ▼
┌────────────────────────────────────────────────────────────────────────┐
│                 DEDICATED HOW TO START SCREEN                          │
│                     (HowToStartScreen.dart)                            │
│                                                                        │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │ 16:9 Video Player Container (Portrait & Auto Landscape Support)   │  │
│  │ • Play/Pause, 10s Skip, Timestamp, Seekbar, Speed & Fullscreen   │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│                                                                        │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │ Video Metadata & Typography                                      │  │
│  │ • Dynamic Title from DB / Cache                                  │  │
│  │ • Full Dynamic Description (Multi-line Amharic/English)          │  │
│  │ • Category & Grade Indicator                                     │  │
│  │ • Offline Download Button with Progress Indicator                │  │
│  └──────────────────────────────────────────────────────────────────┘  │
│                                                                        │
│  ┌──────────────────────────────────────────────────────────────────┐  │
│  │ Related Guides & Tutorials List (3–5 Cached Cards)               │  │
│  └──────────────────────────────────────────────────────────────────┘  │
└────────────────────────────────────────────────────────────────────────┘
                    ▲                                  ▲
                    │                                  │
┌───────────────────┴──────────────────────────────────┴─────────────────┐
│                    DATA PERSISTENCE & SERVICES                         │
│                                                                        │
│  • VideoModel: Added `description` field & strict `videoType` parser   │
│  • VideoService: Strict `getHowToStartVideos()` & `getMotivationVideos`│
│  • OfflineManager: Local cache of 3–5 sample thumbnails & JSON metadata│
│  • Supabase Database: `app_tutorials` & `videos` tables                │
└────────────────────────────────────────────────────────────────────────┘
```

### Component & State Mapping

1. **`VideoModel` Updates**:
   - Add `final String? description;`
   - Include `description` in `fromJson`, `toJson`, and `copyWith`.
   - Ensure `isHowToStart` (`videoType == 'how_to_start'`) and `isMotivation` (`videoType == 'motivation'`) are clean boolean getters.

2. **`HowToStartScreen` Implementation (`lib/screens/how_to_start_screen.dart`)**:
   - Standalone page taking a `VideoModel? initialVideo`, `isDarkMode`, and `languageCode`.
   - Features portrait and landscape playback using standard orientation controllers.
   - YouTube and direct HLS/MP4 playback support with video quality, speed (0.75x, 1.0x, 1.25x, 1.5x), and full seek controls.
   - Full description section rendered below the player with expandable text.
   - List of 3–5 other tutorial guides for seamless navigation.

3. **`HowToStartBanner` & Home Screen Refactoring (`lib/widgets/how_to_start_banner.dart` & `home_screen.dart`)**:
   - Transform `HowToStartBanner` from a small strip that opens a popup dialog into a high-fidelity 16:9 cover card with title, description preview, background styling, and a "ቀጥል / Continue" button that navigates to `HowToStartScreen`.
   - In `HomeScreen`, display separate blocks for:
     1. "እንዴት ልጀምር? (How to Start - Tutorial Guides)"
     2. "የትምህርት ተነሳሽነት (Study Motivation Videos)"
   - If offline, retain the exact layout with cached gradient art, titles, and descriptions.
   - If online, smoothly load database thumbnails.

4. **Thumbnail Caching & Offline Fallback**:
   - Cache up to 5 default tutorial thumbnails and metadata in `SharedPreferences` / local disk.
   - Fast cache retrieval ensures zero flickering on launch.
