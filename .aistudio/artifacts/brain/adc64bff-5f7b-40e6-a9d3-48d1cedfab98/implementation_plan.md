# Ethio Concept Center: Rebranding, Locked Unit Action Hub & Adaptive Icon Architecture

Rebrand the application to "Ethio Concept Center", replace the locked unit video popup with a 4-action Paywall Modal (View Price Plan via database HTML/CSS, In-App Login, How to Start Tutorial, and Send Receipt to Telegram Admin), and optimize the Android adaptive launcher icon with 20% safe-margin padding to eliminate circular mask cropping.

## User Review & Critical Decisions

> [!IMPORTANT]
> The following architectural decisions were clarified and confirmed in Phase 1:

- **Confirmed Decision 1 (Telegram Admin Action)**: The "Send Receipt" action will open the official Telegram admin link (`https://t.me/ethio_concept_admin`) with automated app-level fallback handling, directly routing the student to send their payment screenshot.
- **Confirmed Decision 2 (Price Plan HTML Rendering)**: The "View Price Plan" feature will load dynamic `price_plan_html` directly from the `app_tutorials` database table and display it in an interactive responsive sheet with copyable bank accounts (CBE, Telebirr, Awash Bank, etc.), account owner names, and one-tap copy buttons.
- **Confirmed Decision 3 (Icon Safe-Zone Padding)**: Android launcher icons will be regenerated with a 20% safe-zone margin on a crisp `#FFFFFF` background to ensure the circular mask (`ic_launcher_round`) never clips the logo typography or emblem boundaries.

---

## 1. Overview & Core Concept

- **What It Does**:
  1. **Comprehensive Rebranding**: Updates all mobile and web touchpoints—from Android application labels, APK/AAB build outputs, and `index.html` headers down to in-app app bars and drawer headers—to "Ethio Concept Center".
  2. **Locked Unit Action Paywall**: When students tap on a locked unit (Units 2+ without active subscription), instead of triggering a video popup, the app displays a modern, high-conversion action hub presenting 4 dedicated actions:
     - **View Price Plan**: Loads custom HTML & CSS pricing content from the database with interactive account copy triggers.
     - **Login**: Direct navigation to student authentication.
     - **How to Start**: Direct routing to the video tutorial catalog.
     - **Send Receipt**: Direct launch to the Telegram administrator to submit payment confirmation.
  3. **Adaptive Icon Safe-Zone**: Solves circular masking issues by re-centering and scaling the app emblem with a 20% safety margin.

- **Target Audience / Persona**:
  Ethiopian high school students (Grades 9–12) preparing for national exams, matric tests, and unit mastery who need transparent payment information and seamless onboarding.

- **Key Value**:
  Replaces an intrusive video popup with a high-utility, friction-free paywall workflow where students can immediately view pricing, copy bank details, login, or contact the admin with one tap.

---

## 2. User Experience & Visual Design

### Key User Flows

```
[ Locked Unit Card Tapped ]
           │
           ▼
[ Unit Paywall Action Sheet / Modal ]
   ├── 1. "View Price Plan" ──► Fetches `price_plan_html` from DB ──► Renders interactive HTML modal with 1-tap Copy Bank Info
   ├── 2. "Login"           ──► Pushes Auth / Login Screen
   ├── 3. "How to Start"    ──► Pushes Video / Tutorial Overview Screen
   └── 4. "Send Receipt"    ──► Launches Telegram Admin link (t.me/ethio_concept_admin)
```

### Visual Identity & Theme

- **Aesthetic Direction**: Clean, authoritative, Ethiopian educational aesthetic utilizing deep emerald green (`#006837`), slate surfaces, and high-contrast typography.
- **Color Palette & Tokens**:
  - Dominant Canvas: Light mode `#F8FAFC`, Dark mode `#0F172A`
  - Primary Accent: Ethiopian Emerald (`#006837` / `#059669`)
  - Secondary Accents: Telebirr Blue (`#0084FF`) & Telegram Cyan (`#229ED9`)
  - Border & Hairlines: Subtle 1px dividers (`rgba(255, 255, 255, 0.08)` in dark mode, `#E2E8F0` in light mode)
- **Typography & Hierarchy**:
  - Header & Display: Plus Jakarta Sans with Noto Sans Ethiopic fallback for Amharic text (`font-extrabold tracking-tight`).
  - Action Badges & Copy Triggers: Clean unboxed metadata with mono numbers for account digits (`tabular-nums font-mono`).
- **Interactive Feedback**:
  - Tapping "Copy Account" triggers haptic vibration and an immediate confirmation snackbar ("Account number copied to clipboard!").
  - Locked Unit Modal enters via a smooth spring curve (`cubic-bezier(0.16, 1, 0.3, 1)`).

---

## 3. Key Product Decisions & Trade-Offs

- **Decision 1: Removal of Unit Video Popup in Favor of 4-Action Paywall**
  - *Chosen Approach*: Replace `AppVideoPopupDialog.show(...)` with `LockedUnitActionDialog.show(...)`.
  - *Why*: Video popups create cognitive friction and unexpected data usage for students looking to unlock content. The 4 action buttons provide direct paths to payment, authentication, or orientation.
  - *Alternatives Considered*: Retaining a mini-video preview inside the paywall modal; dismissed because user explicitly requested removing the popup video.

- **Decision 2: Dynamic `price_plan_html` in `app_tutorials` Database Table**
  - *Chosen Approach*: Add `price_plan_html TEXT` column to `app_tutorials` with a rich, responsive default template containing CBE, Telebirr, and Awash Bank details.
  - *Why*: Allows the app owner to update subscription fees, bank accounts, and promotional notes at any time via Supabase without needing to release an APK update.
  - *Alternatives Considered*: Hardcoded JSON pricing table; dismissed because user explicitly requested running custom HTML/CSS code like a website.

- **Decision 3: Android Adaptive Icon Foreground Scaling**
  - *Chosen Approach*: Generate an adaptive foreground icon with a 20% safe-padding margin placed on an `#FFFFFF` background.
  - *Why*: Android adaptive launcher icons apply circular and squirclish masks that cut off outer edges if the artwork touches canvas borders.

---

## 4. Technical Architecture & Data Strategy

### Architecture & Component Diagram

```
┌────────────────────────────────────────────────────────────────────────┐
│                        Ethio Concept Center                             │
├────────────────────────────────────────────────────────────────────────┤
│                                                                        │
│   Video Unit Selection Screen / Grade Video Lessons Screen             │
│   ┌──────────────────────────────────────────────────────────────┐     │
│   │ Locked Unit Card [Unit 2 - 6] (isUnlocked == false)          │     │
│   └──────────────────────────────┬───────────────────────────────┘     │
│                                  │ onUnitTap()                         │
│                                  ▼                                     │
│   ┌──────────────────────────────────────────────────────────────┐     │
│   │           LockedUnitActionDialog / Paywall Sheet              │     │
│   │  - Header: Unit Title & Lock Badge                           │     │
│   │  - Action 1: [ View Price Plan ]                             │     │
│   │  - Action 2: [ Login / Sign In ]                             │     │
│   │  - Action 3: [ How to Start Video ]                          │     │
│   │  - Action 4: [ Send Receipt (Telegram) ]                     │     │
│   └──────┬──────────────┬──────────────┬──────────────┬──────────┘     │
│          │              │              │              │                │
│          ▼              ▼              ▼              ▼                │
│   ┌──────────────┐┌───────────┐ ┌────────────┐ ┌────────────────────┐  │
│   │ PricePlan    ││ Login     │ │ Video      │ │ url_launcher       │  │
│   │ HtmlSheet    ││ Screen    │ │ Tutorial   │ │ (Telegram Admin    │  │
│   │ (Supabase DB)││ (Auth)    │ │ Screen     │ │  t.me/admin)       │  │
│   └──────────────┘└───────────┘ └────────────┘ └────────────────────┘  │
│                                                                        │
└────────────────────────────────────────────────────────────────────────┘
```

### Data Model & Database Schema Changes

1. **`app_tutorials` Schema Update (`supabase_schema.sql`)**:
   ```sql
   ALTER TABLE public.app_tutorials 
   ADD COLUMN IF NOT EXISTS price_plan_html TEXT;
   ```
2. **Seed Data Insertion**:
   Add comprehensive default HTML content for `tut_how_to_start_01` featuring:
   - Commercial Bank of Ethiopia (CBE) account number & holder name
   - Telebirr Merchant / Phone number
   - Awash Bank account number
   - Step-by-step receipt submission instructions
   - Native copy triggers

### Component & State Mapping

- `LockedUnitActionDialog`:
  - `onViewPricePlan()`: Calls `VideoService.fetchPricePlanHtml()` and renders `PricePlanWebSheet` with copyable fields.
  - `onLogin()`: Closes dialog and pushes `LoginScreen`.
  - `onHowToStart()`: Closes dialog and navigates to `VideoSubjectSelectionScreen` or opens how-to-start tutorial.
  - `onSendReceipt()`: Invokes `launchUrl(Uri.parse('https://t.me/ethio_concept_admin'), mode: LaunchMode.externalApplication)`.
