# Implementation Plan: Video Tab Overhaul, YouTube Multi-Video Units, Google Drive Streaming & Offline Hub Modernization

## 1. Overview & Objectives
This plan covers the complete overhaul of the Video Tab experience in the Ethio Concept Center Flutter application based on user feedback and selected requirements:
- **New Course Title Source**: Bind the "New Course" banner exclusively to the App Tutorial/How-to-Start video metadata.
- **Offline Data Caching**: Implement local persistent caching (via `SharedPreferences`/local cache layer) for course, unit, and video data on app startup and online synchronization.
- **Branded Image Fallbacks ("Image Loading Field")**: Ensure all subject cards and video lists have an elegant, branded educational cover/thumbnail placeholder when database cover images are empty or loading.
- **Brand-New Subject Video Browser**: Replace the legacy page after subject selection with a fresh, modern page that matches the Video tab aesthetics.
- **Expandable Multi-Video Unit Structure**: Allow each unit to contain multiple video parts/lessons with YouTube integration (clean Play Store / YouTube card UI).
- **Dual-Source Video Streaming & Downloading**: Expand the storage system to support both Supabase storage and Google Drive video URLs with direct playback and local offline downloads.
- **Offline Hub Visual Parity**: Redesign the Offline tab video cards to match the exact styling, badges, progress bars, and play controls of the Video tab.
- **Card Geometry Fine-Tuning**: Decrease Video card height by 3% and expand horizontal width by 2% for optimal mobile touch ergonomics.

---

## 2. Architecture & File Breakdown

### A. Data Caching & Video Model Enhancements
* **`lib/models/video_model.dart`**:
  * Expand `VideoModel` to support `driveUrl`, `youtubeId`, `partNumber`, `unitNumber`, and `isGoogleDrive`.
  * Add parsing logic for Google Drive direct stream & download links (e.g., converting Google Drive file IDs into streaming/download endpoints).
* **`lib/services/video_cache_service.dart`** *(new or extended service)*:
  * Persistent caching of fetched videos and units to local storage for instant launch without network latency.
  * Background cache synchronization when online.

### B. Video Tab & Subject Selection Overhaul
* **`lib/screens/home_screen.dart` (`_buildVideosTab`)**:
  * Update "New Course" title to derive exclusively from the How-to-Start/App Tutorial metadata.
  * Adjust card dimensions: decrease height by 3% and expand horizontal width by 2%.
  * Add branded educational fallback placeholders ("Image Loading Field") for empty database thumbnails.
* **`lib/screens/video_unit_selection_screen.dart`**:
  * Completely replace the post-subject-selection page with the modern Video Tab layout.
  * Build an expandable Unit accordion showing multiple video parts per unit.
  * Integrate YouTube video card presentation (thumbnail, part indicator, duration, stream source badges).

### C. Video Player & Google Drive / Storage Integration
* **`lib/screens/video_player_screen.dart` & `lib/screens/video_lesson_screen.dart`**:
  * Support direct Google Drive video streaming and Supabase storage playback.
  * YouTube embed player fallback for YouTube-hosted course videos.
  * Download manager supporting Google Drive and Supabase storage downloads with accurate progress percentages.

### D. Offline Hub Tab Redesign
* **`lib/screens/home_screen.dart` (`_buildOfflineTab`)**:
  * Re-architect downloaded and downloading video cards to mirror the exact aesthetic, elevation, gradient overlays, and typography of the main Video Tab.
  * Instant offline playback triggers and storage management indicators.

### E. How-to-Start Video Polish
* **`lib/screens/how_to_start_screen.dart`**:
  * Refine the layout, hero video card, and step-by-step guidance indicators with high-contrast, modern styling.

---

## 3. Step-by-Step Implementation Steps

1. **Step 1: Video Model & Google Drive URL Resolver**
   * Enhance `VideoModel` to detect Google Drive URLs and extract file IDs.
   * Add helper methods to transform Drive URLs into direct stream/download URLs.
2. **Step 2: Startup Caching Layer & Placeholder Components**
   * Implement `VideoCacheService` to serialize video metadata to disk upon fetch.
   * Build `BrandedThumbnailPlaceholder` with grade/subject-specific vector gradients and icons for null thumbnails.
3. **Step 3: Redesign Post-Subject-Selection Screen**
   * Rebuild `video_unit_selection_screen.dart` to match the Video tab visual language.
   * Implement expandable unit chapters supporting multiple video episodes/parts per unit with YouTube-style cards.
4. **Step 4: Dimension Adjustments on Video Tab**
   * Adjust Video card aspect ratio and padding: reduce height by 3% and increase card width by 2%.
   * Restrict "New Course" banner title strictly to app tutorial source.
5. **Step 5: Offline Hub Visual Parity**
   * Upgrade downloaded items in the Offline Hub to match the Video tab card designs.
6. **Step 6: Verification & Compilation**
   * Run code analysis and verify all routes, playback, offline sync, and downloads compile cleanly.
