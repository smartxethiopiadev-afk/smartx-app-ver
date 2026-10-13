# Implementation Plan: Dynamic HTML/CSS Price Plans, Offline Connectivity Detection, and Menu Bar Policy Integration

## 1. Overview & Objectives
This plan outlines the implementation of:
1. **Offline Internet Alert for "View Price"**: Check connectivity before opening price plans. If offline, display a clear prompt asking the user to turn on Mobile Data / Wi-Fi. If online, fetch live package HTML directly from the database `price_plans` table and eliminate all static mock data.
2. **Rich HTML & CSS Styling for Price Plans**: Render the price plan HTML with support for background colors, rounded boxes, styled buttons, badges, and bank payment instructions, ensuring no "Continue" button appears in the popup.
3. **Clean SQL Update Script**: Provide a ready-to-run SQL script creating/updating the `price_plans` table with an elegant, modern white-background HTML/CSS pricing template.
4. **Menu Bar / Drawer Header & Policy Links**:
   - Set the drawer header title prominently to **Ethio Concept Center**.
   - Include direct links for **Price Policy** (opens an in-app bottom sheet) and **Privacy Policy** (opens external web link via browser).

---

## 2. Architecture & File Breakdown

### A. Price Plan Connectivity & HTML Modal
* **`lib/widgets/upgrade_telegram_modal.dart` & `lib/widgets/locked_unit_paywall_dialog.dart`**:
  * Add pre-flight network check (`OfflineManager.isNetworkAvailable()`). If offline, show a styled alert prompting the user to activate mobile data/Wi-Fi.
  * In `UpgradeTelegramModal`, replace hardcoded mock pricing cards with a dynamic HTML renderer that fetches `html_content` from the `price_plans` table.
  * Parse HTML/CSS styles (box layouts, buttons, border radii, colors, text hierarchies).
  * Ensure no secondary "Continue" button is rendered.

### B. Database Service & SQL Script
* **`lib/services/price_plan_service.dart`** *(new service)*:
  * Queries `price_plans` table in Supabase (`grade`, `subject`, `html_content`, `is_active`).
  * Caches fetched HTML content for seamless session performance.
* **`price_plans_template.sql`**:
  * SQL migration and update statements for creating the `price_plans` table and seeding responsive, white-themed HTML/CSS pricing plans.

### C. Menu Bar / Drawer Header & Policy Links
* **`lib/screens/home_screen.dart` (Drawer)**:
  * Set the primary header title to **Ethio Concept Center**.
  * Add a dedicated policy row below the profile/title featuring:
    * **Price Policy** (`Icons.receipt_long_rounded`): opens an in-app bottom sheet detailing subscription terms, validity periods, and transfer verification.
    * **Privacy Policy** (`Icons.policy_rounded`): opens the official policy URL in an external browser via `url_launcher`.

---

## 3. Step-by-Step Implementation Steps

1. **Step 1: Network Check & Price Plan Service**
   * Create `PricePlanService` to fetch live HTML content from `price_plans` table.
   * Update `_openPricePlans()` in `LockedUnitPaywallDialog` to check connectivity first and alert the student if offline.

2. **Step 2: Rich HTML/CSS Price Dialog without Continue Button**
   * Refactor `UpgradeTelegramModal` to dynamically render database HTML with custom CSS styles (card containers, payment buttons, bank account boxes).
   * Remove any "Continue" or secondary dismiss action buttons from the popup layout.

3. **Step 3: Menu Bar Header & Policy Navigation**
   * Update the Drawer header in `home_screen.dart` with "Ethio Concept Center" title.
   * Add the Price Policy bottom sheet and Privacy Policy external browser link.

4. **Step 4: Create SQL Template Script**
   * Author `price_plans_template.sql` containing clean, mobile-optimized HTML/CSS templates with white backgrounds, modern pill badges, Telebirr/CBE payment boxes, and direct registration buttons.

5. **Step 5: Verification & Analysis**
   * Run `flutter analyze` across modified files and test HTTP server status.
