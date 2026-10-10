# Ethio Concept Center Home Banner Showcase

An interactive, high-definition banner carousel integrated directly beneath the **Hello Students** header on the Home Screen. This replaces the generic sample feature cards with all four uploaded **Ethio Concept Center** academic achievement banners, formatted to their authentic wide-aspect banner ratio, featuring auto-sliding transitions, smooth swipe gestures, active dot indicators, and full-screen view or grade/subject deep-linking on tap.

---

## User Review & Critical Decisions

> [!IMPORTANT]
> The clarifying questions have been confirmed by the user:
> - **Banner Selection**: All 4 uploaded Ethio Concept Center banners will be included in an auto-sliding rotating carousel.
> - **Tap Interaction**: Tapping any banner card opens a full-screen high-resolution view with zoom support and direct navigation buttons to relevant curriculum subjects (Mathematics, Chemistry, History, and general Grade 9–12 streams).
> - **Card Ratio & Sizing**: The carousel respects the wide panoramic banner ratio (~2.5:1 / 21:9) of the original artwork, preserving all typography, student badges, and graphics without clipping or letterbox distortion.

- **Confirmed Decision 1**: Carousel displays all 4 banners sequentially with a 5-second auto-play cycle and manual touch swiping.
- **Confirmed Decision 2**: Interactive banner tap triggers an enhanced full-screen preview dialog with quick shortcuts to explore Grade 9–12 subjects.
- **Confirmed Decision 3**: Aspect ratio is tuned to the wide banner dimensions with rounded corners (`18px`), ambient shadow, and dark/light adaptive styling.

---

## 1. Overview & Core Concept

- **What It Does**: Upgrades the primary hero real estate directly beneath the "Hello Students! 👋" greeting in `HomeScreen`. The previous generic vector cards are replaced with high-impact, authentic Ethiopian curriculum achievement banners from Ethio Concept Center highlighting student success (Grade 9–12 A+ scores, Mathematics, Chemistry, and History).
- **Target Audience / Persona**: Ethiopian secondary school students (Grades 9–12) preparing for national matric exams, unit tests, and daily school coursework.
- **Key Value**: Provides immediate motivation, clear academic role models, and instant recognition of Ethio Concept Center's comprehensive Grade 9–12 learning materials.

---

## 2. User Experience & Visual Design

### Key User Flows
1. **Zero-State / Home Screen Load**: As soon as the student opens the application or selects the Home tab, the carousel seamlessly renders beneath the welcome search bar.
2. **Auto-Sliding & Paging**:
   - The carousel smoothly auto-slides every 5 seconds with an ease-in-out curve.
   - Paging dots beneath the banner animate their width (expanded pill for active, subtle circle for inactive) matching the active banner.
3. **Manual Touch Interaction**:
   - Students can freely swipe left or right to inspect individual banners.
   - Auto-play pauses during active user touch and resumes gracefully.
4. **Banner Tap & Deep Linking**:
   - Tapping Banner 1 (All Subjects / General 95/100) opens the inspection sheet with direct access to Grade 9–12 curriculum.
   - Tapping Banner 2 (Mathematics A+) offers a 1-tap shortcut to Mathematics lessons and model questions.
   - Tapping Banner 3 (History 95/100) offers a 1-tap shortcut to History lessons.
   - Tapping Banner 4 (Chemistry 95/100) offers a 1-tap shortcut to Chemistry lessons.

### Visual Identity & Theme
- **Aesthetic Direction**: Vibrant, motivational Ethiopian academic branding featuring the national green/yellow/red accent ribbons, crisp chalkboard and classroom backgrounds, and clear high-contrast typography.
- **Aspect Ratio & Geometry**:
  - Wide panoramic banner ratio (`2.5:1` / `21:9`) optimized for mobile viewports without vertical crowding.
  - Border radius: `18px` with clipping to ensure clean corners.
  - Subtle ambient elevation glow matching the primary color of each banner (emerald green for general, royal blue for mathematics, warm gold for history, teal/emerald for chemistry).
- **Indicators**:
  - Segmented dot indicators with active expansion (`22px` width) and smooth 250ms duration.
  - Adaptive light/dark palette integration.

---

## 3. Key Product Decisions & Trade-Offs

- **Decision 1: Embedded Multi-Banner Carousel vs Single Static Banner**
  - *Chosen Approach*: Multi-banner auto-scrolling carousel with all 4 items.
  - *Why*: Balances motivation across multiple subjects (Math, Chemistry, History, and General All-Subjects) while keeping the viewport uncluttered.
  - *Alternatives Considered*: Stacking 4 static banners vertically would push grade cards and video lessons too far below the fold.

- **Decision 2: Image Asset Rendering Strategy**
  - *Chosen Approach*: Implement a dual-mode asset architecture:
    1. Dedicated asset storage in `assets/images/banners/` for 100% offline instant zero-network rendering.
    2. Fallback high-fidelity Flutter custom painter / vector cards with identical copy, typography, and badges should any local asset fail to load.
  - *Why*: Guarantees zero broken images and offline reliability even in low-connectivity areas of Ethiopia.

- **Decision 3: Aspect Ratio Optimization**
  - *Chosen Approach*: Dynamically calculate container height using `AspectRatio(aspectRatio: 2.5)` or responsive height constraints (`150px`–`180px` on phones, scaling on tablets).
  - *Why*: Preserves the natural framing of the student photos, test scores, and Ethio Concept Center logos without cropping essential text.

---

## 4. Technical Architecture & Data Strategy

```
┌─────────────────────────────────────────────────────────────┐
│                    HomeScreen (main.dart)                   │
├─────────────────────────────────────────────────────────────┤
│  [Zone 0] Hello Students! Header + Search Field             │
├─────────────────────────────────────────────────────────────┤
│  [Zone 1] ImageSliderCarousel (REPLACED HERO SHOWCASE)     │
│    ├── CarouselSlider.builder                               │
│    │     ├── Slide 1: Ethio Concept Center - All Subjects   │
│    │     ├── Slide 2: Mathematics A+ (Dream, Study, Achieve)│
│    │     ├── Slide 3: History 95/100 (Historical Thinking)  │
│    │     └── Slide 4: Chemistry 95/100 (Quality Lessons)   │
│    ├── Interactive Tap Handler                              │
│    │     └── FullScreenBannerModal / Subject Deep Link      │
│    └── Smooth Animated Dots Indicator                       │
├─────────────────────────────────────────────────────────────┤
│  [Zone 2] How to Start Tutorial Banner (16:9 Cover)         │
├─────────────────────────────────────────────────────────────┤
│  [Zone 3] Grade 9 - 12 Interactive Curriculum Cards         │
├─────────────────────────────────────────────────────────────┤
│  [Zone 4] Study Motivation & Video Lessons Section          │
└─────────────────────────────────────────────────────────────┘
```

### Component & State Structure
1. **`lib/widgets/image_slider_carousel.dart`**:
   - Updated slide model array with 4 items containing title, subtitle, subject route target, theme colors, and banner asset identifiers.
   - Enhanced `CarouselOptions` with optimal aspect ratio, auto-play interval of 5 seconds, and responsive scaling.
   - Modal bottom sheet / dialog viewer for full-screen inspection when tapped.
2. **`pubspec.yaml`**:
   - Register banner image paths under `assets/images/` to enable Flutter asset packaging.
3. **`lib/screens/home_screen.dart`**:
   - Connect banner navigation callbacks to deep-link directly into the corresponding grade/subject screens when a banner is tapped.
