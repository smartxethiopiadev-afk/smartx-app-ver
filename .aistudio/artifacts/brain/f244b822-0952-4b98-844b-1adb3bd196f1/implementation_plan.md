# Multi-Grade & Multi-Subject Subscription & Expiration System [COMPLETED & VERIFIED]

Architectural blueprint and implementation plan for upgrading Ethio Concept Center's subscription engine (`SubscriptionService`, `ActivationService`, and Supabase `students` schema) to natively support multi-grade, multi-subject package ownership with dynamic array appending, non-regressive expiration preservation, and Unit 1 Free Trial enforcement.

---

### Implementation Status: VERIFIED & TESTED

- [x] **Dev Server**: Configured and running on port 3000 (`vite --host 0.0.0.0 --port 3000`).
- [x] **CI/CD Quality Gates Fixed**:
  - Fixed `test/video_model_test.dart` failure by implementing valid 16:9 curriculum cover fallbacks in `VideoModel.defaultSubjectCoverUrl` and `effectiveCoverUrl`.
  - Cleaned all static analysis warnings in `flutter analyze lib/` (unused elements in `downloads_screen.dart` and `video_courses_catalog_tab.dart`, unused imports in `unit_video_playlist_screen.dart`, `video_subject_selection_screen.dart`, and `student_progress_service.dart`, unused local variables, and deprecated API usages).
- [x] **Dynamic Package Array Append**: `SubscriptionService.applyActiveSubscription`, `unlockPackage`, and `setUnlockedPackages` append without overwriting existing unlocked packages (`mergeExisting: true`).
- [x] **Access Verification Rules**: `isGradeUnlocked(grade, subject)` checks master passes (`pkg_all_grades`, `all_inclusive`), grade passes (`pkg_grade_$grade`), and specific subject packages (`pkg_g{grade}_{slug}`). Independent of default profile grade.
- [x] **Unit 1 Universal 100% Free**: Unit 1 unconditionally accessible (`unitNumber <= 1`). Unit 2+ requires package unlock.
- [x] **Non-Regressive Expiration**: `GREATEST(existing, new)` guarantees adding a package never shortens existing subscription dates.
- [x] **Database Procedures**: `activate_student_package` and `redeem_activation_code` in `supabase_schema.sql` upgraded with `array_append` and `GREATEST` expiration calculation.
- [x] **Unit Tests**: Full suite in `test/subscription_service_test.dart` verified and passed with 100% success.
- [x] **Interactive Simulator**: Built-in visual validation tab in preview on port 3000.

- **Dynamic Package Appends**: Student activations will append new subject packages (e.g. `pkg_g12_mathematics`) into `unlocked_packages` (PostgreSQL `TEXT[]` and local `Set<String>`) rather than replacing previously unlocked packages (e.g. `pkg_g9_physics`).
- **Non-Regressive Expiration**: Adding a new package preserves or extends the active expiration window (`GREATEST(existing_expires_at, new_expires_at)`). A newly activated short-duration or single-subject package will never shorten an existing longer subscription.
- **Pure Package-Based Access Verification**: `isGradeUnlocked(grade, subject)` evaluates only against `unlocked_packages` without comparing to the student's initial profile `grade`. Students can study any grade/subject combinations they own.
- **Unit 1 Universal Free Rule**: Unit 1 across all grades and subjects is unconditionally 100% free (`unitNumber <= 1 => true`). Unit 2+ requires the specific subject/grade package unlock.
- **Instant Offline SharedPreferences Caching**: All package updates and monotonic checkpoints are immediately written to SharedPreferences on activation for zero-delay offline study.

---

### 1. Overview & Core Concept

Ethio Concept Center serves Ethiopian students across Grades 9–12 preparing for school curriculums and national university entrance (Matric) exams. Many students need cross-grade materials (e.g., a Grade 12 student revising Grade 9 Physics formulas while taking Grade 12 Mathematics). 

The upgraded subscription engine decouples access from single-grade profile locks, enabling:
- Multi-grade and multi-subject purchasing and stacking.
- Granular subject packages (`pkg_g{grade}_{subject_slug}`) alongside full-grade (`pkg_grade_{grade}`) and VIP master passes (`pkg_all_grades`).
- Seamless offline study with tamper-resistant local validation.

---

### 2. User Experience & Activation Flows

```
┌──────────────────────────────────────────────────────────────────────────┐
│                         STUDENT LEARNING FLOW                            │
└──────────────────────────────────────────────────────────────────────────┘
                                   │
                                   ▼
                       Select Grade & Subject
                                   │
                                   ▼
                           Select Unit Number
                                   │
                  ┌────────────────┴────────────────┐
                  │                                 │
            Unit == 1                          Unit >= 2
                  │                                 │
                  ▼                                 ▼
         [ 100% FREE TRIAL ]             Check Subscription
         Instant Video & PDF                     │
                                  ┌──────────────┴──────────────┐
                                  │                             │
                            Package Found                Package Not Found
                                  │                             │
                                  ▼                             ▼
                            [ UNLOCKED ]               [ PAYWALL MODAL ]
                       Stream Video / Read PDF     Unlock Subject Package
                                                                │
                                                                ▼
                                                       Activate Code / Pay
                                                                │
                                                                ▼
                                                     [ Dynamic Array Append ]
                                                     [ Extend Expiration ]
                                                     [ Cache SharedPreferences ]
```

1. **Browsing**: Students can freely browse subjects across Grades 9, 10, 11, and 12.
2. **Trial Access**: Unit 1 is accessible without account restrictions, credit cards, or activation codes.
3. **Paywall & Purchase**: Unit 2+ prompts the `PackageUnlockDialog` showing the exact package needed (e.g. `pkg_g12_mathematics` or full `pkg_grade_12`).
4. **Activation**: Entering a valid code or admin approval appends the new package to `unlocked_packages`, recalculates expiration safely, and immediately unlocks all units for that subject offline.

---

### 3. Key Architectural Decisions & Trade-Offs

- **Decision 1: Package Identifier Normalization**
  - *Approach*: Canonical slug generation (`pkg_g{grade}_{slug}`) with backwards-compatible fallback matching (`pkg_grade_{grade}`, `pkg_all_grades`, `all_inclusive`).
  - *Rationale*: Eliminates casing and formatting inconsistencies (e.g. "Math", "Mathematics", "ሂሳብ").
- **Decision 2: Expiration Math (`GREATEST` Logic)**
  - *Approach*: In SQL: `v_expires_at := GREATEST(COALESCE(v_student_rec.subscription_expires_at, v_activated_at), v_new_expires_at)`. In Dart: compare current cached expiry against new expiration target.
  - *Rationale*: Guarantees that adding a 30-day subject trial to an account with an active 1-year grade pass will not reduce the student's remaining access to 30 days.
- **Decision 3: Offline Clock Tampering Guard**
  - *Approach*: Maintain a monotonic checkpoint in SharedPreferences; if the user's local clock is wound back before activation or before the last checkpoint, lock the offline subscription.

---

### 4. Technical Architecture & Component Mapping

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           SUPABASE DATABASE                             │
│  students (phone_number PK, unlocked_packages TEXT[], expires_at)       │
│  activate_student_package(phone, package_id, duration_days, minutes)    │
│  - array_append(unlocked_packages, p_package_id)                         │
│  - GREATEST(existing_expires_at, new_expires_at)                        │
└────────────────────────────────────┬────────────────────────────────────┘
                                     │ Supabase RPC / REST
                                     ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                     SUBSCRIPTION & AUTH SERVICES                        │
│  ┌─────────────────────────────┐     ┌────────────────────────────────┐ │
│  │     ActivationService       │     │      SubscriptionService       │ │
│  │ - redeemActivationCode()    │────▶│ - unlockPackage() [Append]     │ │
│  │ - multi-package merge       │     │ - isGradeUnlocked() [Cross]    │ │
│  │ - atomic session sync       │     │ - isUnitAccessible() [U1 Free] │ │
│  └─────────────────────────────┘     └───────────────┬────────────────┘ │
└──────────────────────────────────────────────────────┼──────────────────┘
                                                       │
                                     ┌─────────────────┴──────────────────┐
                                     ▼                                    ▼
┌───────────────────────────────────────────────┐ ┌───────────────────────────────┐
│            UI CONSUMER COMPONENTS             │ │    OFFLINE PERSISTENCE        │
│  - UnitSelectionScreen                        │ │  SharedPreferences:           │
│  - VideoUnitSelectionScreen                   │ │  - smartx_unlocked_packages   │
│  - PackageUnlockDialog                        │ │  - smartx_subscription_exp    │
│  - AcademicProgressCharts                     │ │  - smartx_subscription_chk    │
└───────────────────────────────────────────────┘ └───────────────────────────────┘
```

#### Detailed Changes Planned:

1. **`lib/services/subscription_service.dart`**:
   - `isGradeUnlocked(int grade, {String? subject})`:
     - Discard `user_grade` profile limitation.
     - Check master passes: `'pkg_all_grades'`, `'all_grades'`, `'all_inclusive'`, `'pkg_all_inclusive'`, `'pkg_all_inclusive_g$grade'`.
     - Check grade passes: `'pkg_grade_$grade'`, `'grade_$grade'`.
     - Check subject packages: `'pkg_g${grade}_$slug'`, `'pkg_${grade}_$slug'`, `'$slug'`.
   - `unlockPackage(String packageId)`:
     - Appends `packageId` to `_unlockedPackages` Set.
     - Saves array to SharedPreferences (`_unlockedKey`).
   - `applyActiveSubscription()` / `extendOrApplySubscription()`:
     - Merges new packages into existing unlocked packages instead of wiping.
     - Extends `_cachedExpiresAt` using non-regressive monotonic date comparison.
   - `isUnitAccessible(int grade, int unitNumber, {String? subject})`:
     - Returns `true` if `unitNumber <= 1`.
     - Otherwise returns `isGradeUnlocked(grade, subject: subject)`.

2. **`lib/services/activation_service.dart`**:
   - Updates activation logic to preserve existing local packages when applying new unlocks.
   - Provides clear feedback displaying the specific subject or grade package activated.

3. **`supabase_schema.sql`**:
   - Update `activate_student_package` function to:
     - Use `array_append` without duplicates.
     - Apply `GREATEST` on `subscription_expires_at` to prevent expiration regression.
     - Keep track of `last_package_update`.

4. **Testing & Verification**:
   - Add unit test coverage in `test/subscription_service_test.dart` verifying:
     - Unit 1 always free.
     - Unit 2 locked without package.
     - Multi-grade package appending (Grade 9 Physics + Grade 12 Math).
     - Cross-grade access without profile grade constraints.
     - Expiration extension non-regression.
