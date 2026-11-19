import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'credential_auth_service.dart';
import 'device_service.dart';
import 'session_service.dart';

class SubscriptionService {
  static const String _unlockedKey = 'smartx_unlocked_packages';
  static const String _activatedAtKey = 'smartx_subscription_activated_at';
  static const String _expiresAtKey = 'smartx_subscription_expires_at';
  static const String _checkpointKey = 'smartx_subscription_last_checkpoint';
  static const String _statusKey = 'smartx_subscription_status';
  static Set<String> _unlockedPackages = {};
  static bool _isLoaded = false;
  static DateTime? _cachedActivatedAt;
  static DateTime? _cachedExpiresAt;
  static DateTime? _cachedCheckpoint;
  static final List<VoidCallback> _listeners = [];

  // Security & Brute-force rate limiting
  static int _failedAttemptsCount = 0;
  static DateTime? _lastFailedAttemptTime;

  static void addListener(VoidCallback listener) {
    if (!_listeners.contains(listener)) {
      _listeners.add(listener);
    }
  }

  static void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  static void _notifyListeners() {
    for (final listener in _listeners) {
      try {
        listener();
      } catch (e) {
        debugPrint("[SubscriptionService] Listener error: $e");
      }
    }
  }

  /// Helper to convert any subject title to standard deterministic slug
  static String normalizeSubjectSlug(String subject) {
    final s = subject.trim().toLowerCase();
    if (s.contains('math')) return 'mathematics';
    if (s.contains('phys')) return 'physics';
    if (s.contains('chem')) return 'chemistry';
    if (s.contains('bio')) return 'biology';
    if (s.contains('eng')) return 'english';
    if (s.contains('civ')) return 'civics';
    if (s.contains('geo')) return 'geography';
    if (s.contains('hist')) return 'history';
    if (s.contains('econ')) return 'economics';
    if (s.contains('agri') || s.contains('agr')) return 'agriculture';
    if (s.contains('ict') || s.contains('tech')) return 'ict';
    return s.replaceAll(RegExp(r'[^a-z0-9]'), '_');
  }

  /// Get standard unique subject package ID
  static String getSubjectPackageId(int grade, String subject) {
    final slug = normalizeSubjectSlug(subject);
    return 'pkg_g${grade}_$slug';
  }

  /// Get standard grade package ID
  static String getGradePackageId(int grade) {
    return 'pkg_grade_$grade';
  }

  /// Completely revokes and clears any active premium package session locally
  static Future<void> revokeSession() async {
    _unlockedPackages.clear();
    _cachedActivatedAt = null;
    _cachedExpiresAt = null;
    _cachedCheckpoint = null;
    _isLoaded = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_unlockedKey);
      await prefs.remove(_activatedAtKey);
      await prefs.remove(_expiresAtKey);
      await prefs.remove(_checkpointKey);
      await prefs.remove('smartx_activation_code');
      await prefs.setString(_statusKey, 'revoked');
    } catch (e) {
      debugPrint('[SubscriptionService] revokeSession notice: $e');
    }
    _notifyListeners();
  }

  /// Initialize local subscription state from SharedPreferences
  static Future<void> init() async {
    if (_isLoaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool isAuth = prefs.getBool('is_authenticated') ?? false;
      final String? sessionToken = prefs.getString('smart_learn_session_token');

      if (!isAuth || sessionToken == null || sessionToken.isEmpty) {
        _unlockedPackages.clear();
        _cachedActivatedAt = null;
        _cachedExpiresAt = null;
        _cachedCheckpoint = null;
        await prefs.remove(_unlockedKey);
        _isLoaded = true;
        return;
      }

      final List<String>? savedList = prefs.getStringList(_unlockedKey);
      if (savedList != null) {
        _unlockedPackages = savedList.toSet();
      }

      // Check activation and expiration timestamps
      final String? actStr = prefs.getString(_activatedAtKey);
      if (actStr != null && actStr.isNotEmpty) {
        _cachedActivatedAt = DateTime.tryParse(actStr);
      }

      final String? checkStr = prefs.getString(_checkpointKey);
      if (checkStr != null && checkStr.isNotEmpty) {
        _cachedCheckpoint = DateTime.tryParse(checkStr);
      }

      final String? expStr = prefs.getString(_expiresAtKey);
      if (expStr != null && expStr.isNotEmpty) {
        final expiresAt = DateTime.tryParse(expStr);
        _cachedExpiresAt = expiresAt;

        // Verify offline expiration
        if (isSubscriptionExpiredSync()) {
          _unlockedPackages.clear();
          await prefs.setStringList(_unlockedKey, []);
          await prefs.setString(_statusKey, 'expired');
        } else {
          // Record valid monotonic checkpoint
          final now = DateTime.now().toUtc();
          _cachedCheckpoint = now;
          await prefs.setString(_checkpointKey, now.toIso8601String());
        }
      }

      _isLoaded = true;
    } catch (e) {
      debugPrint("[SubscriptionService] Init error: $e");
    }
  }

  /// Synchronously checks if cached subscription has expired (with offline anti-clock-tampering)
  /// "የ expired system ከ 5 minutes - 2 3 year's የሚቆይ ሆኖ offline ጨምር expired የሚሆነው
  /// ከዛም ደሞ የሚቆጥረው active ከሆነበት ጀምሮ ነው"
  static bool isSubscriptionExpiredSync() {
    if (_cachedExpiresAt != null) {
      final now = DateTime.now().toUtc();
      
      // 1. Natural expiration: current time is after expiration target
      if (now.isAfter(_cachedExpiresAt!.toUtc())) {
        return true;
      }

      // 2. Anti-tampering check: if user winds device clock back before activation date
      if (_cachedActivatedAt != null && now.isBefore(_cachedActivatedAt!.toUtc())) {
        debugPrint('[Subscription] Device clock appears manipulated (before activation). Locking.');
        return true;
      }

      // 3. Anti-tampering check: if user winds device clock backwards compared to last checkpoint
      if (_cachedCheckpoint != null && now.add(const Duration(minutes: 2)).isBefore(_cachedCheckpoint!.toUtc())) {
        debugPrint('[Subscription] Device clock wound back past last checkpoint. Locking.');
        return true;
      }
    }
    return false;
  }

  /// Checks if the current subscription or package access has expired
  static Future<bool> isSubscriptionExpired() async {
    await init();
    return isSubscriptionExpiredSync();
  }

  /// Sets an active subscription starting NOW with duration (supports 5 minutes to 3 years).
  /// Dynamic Package Array Append: appends packages to existing unlocked packages by default.
  /// Expiration Logic: preserves or extends expiration date so new packages never prematurely expire previously active subjects.
  static Future<void> applyActiveSubscription({
    required List<String> packages,
    Duration duration = const Duration(days: 365),
    String? activationCode,
    bool mergeExisting = true,
  }) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toUtc();
    final candidateExpires = now.add(duration);

    _cachedActivatedAt ??= now;
    _cachedCheckpoint = now;

    // 1. Dynamic Package Array Append: preserve existing unlocked packages
    if (mergeExisting) {
      _unlockedPackages.addAll(packages);
    } else {
      _unlockedPackages = packages.toSet();
    }

    // 2. Expiration Logic: extend or preserve so adding a new package never shortens existing subscription
    if (_cachedExpiresAt == null || candidateExpires.isAfter(_cachedExpiresAt!)) {
      _cachedExpiresAt = candidateExpires;
    }

    await prefs.setString(_activatedAtKey, _cachedActivatedAt!.toIso8601String());
    await prefs.setString(_expiresAtKey, _cachedExpiresAt!.toIso8601String());
    await prefs.setString(_checkpointKey, now.toIso8601String());
    await prefs.setStringList(_unlockedKey, _unlockedPackages.toList());
    await prefs.setString(_statusKey, 'active');
    if (activationCode != null && activationCode.isNotEmpty) {
      await prefs.setString('smartx_activation_code', activationCode);
    }
    _notifyListeners();
  }

  /// Returns the expiration date or null if lifetime
  static Future<DateTime?> getSubscriptionExpiresAt() async {
    await init();
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? expStr = prefs.getString(_expiresAtKey);
      if (expStr != null && expStr.isNotEmpty) {
        return DateTime.tryParse(expStr);
      }
    } catch (_) {}
    return null;
  }

  /// Returns remaining minutes until subscription expires, or -1 if expired, null if unlimited
  static Future<int?> getRemainingMinutes() async {
    final exp = await getSubscriptionExpiresAt();
    if (exp == null) return null;
    final diff = exp.difference(DateTime.now().toUtc()).inMinutes;
    return diff > 0 ? diff : 0;
  }

  /// Caches unlocked packages to local SharedPreferences immediately upon activation for seamless offline access.
  /// If [mergeExisting] is true, appends new packages without overwriting existing ones.
  static Future<void> setUnlockedPackages(List<String> packages, {bool mergeExisting = false}) async {
    await init();
    if (mergeExisting) {
      _unlockedPackages.addAll(packages);
    } else {
      _unlockedPackages = packages.toSet();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_unlockedKey, _unlockedPackages.toList());
    _notifyListeners();
  }

  /// Directly applies unlocked packages and expiration date from Supabase `students` record.
  /// Seamlessly loads admin upgrades for student's phone number without requiring activation codes.
  static Future<void> applyStudentSubscriptionRecord(Map<String, dynamic> record) async {
    await init();
    final prefs = await SharedPreferences.getInstance();

    // 1. Unlocked Packages Array (Strings)
    final List<dynamic>? rawPkgs = record['unlocked_packages'] as List<dynamic>?;
    List<String> pkgs = [];
    if (rawPkgs != null) {
      pkgs = rawPkgs
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    _unlockedPackages = pkgs.toSet();
    await prefs.setStringList(_unlockedKey, pkgs);

    // 2. Activated At
    final dynamic rawActivatedAt =
        record['subscription_activated_at'] ?? record['activated_at'];
    if (rawActivatedAt != null) {
      final actStr = rawActivatedAt.toString();
      _cachedActivatedAt = DateTime.tryParse(actStr);
      await prefs.setString(_activatedAtKey, actStr);
    }

    // 3. Expiration At
    final dynamic rawExpiresAt =
        record['subscription_expires_at'] ?? record['expires_at'];
    if (rawExpiresAt != null) {
      final expStr = rawExpiresAt.toString();
      _cachedExpiresAt = DateTime.tryParse(expStr);
      await prefs.setString(_expiresAtKey, expStr);
    } else if (record['duration_days'] != null && _cachedActivatedAt != null) {
      final int days = (record['duration_days'] as num).toInt();
      final expDate = _cachedActivatedAt!.add(Duration(days: days));
      _cachedExpiresAt = expDate;
      await prefs.setString(_expiresAtKey, expDate.toIso8601String());
    }

    // 4. Update status and verify expiration
    if (isSubscriptionExpiredSync()) {
      _unlockedPackages.clear();
      await prefs.setStringList(_unlockedKey, []);
      await prefs.setString(_statusKey, 'expired');
    } else if (pkgs.isNotEmpty) {
      await prefs.setString(_statusKey, 'active');
    }

    _notifyListeners();
  }

  /// Unlocks a specific package by dynamically appending it to the student's unlocked packages array.
  /// Extends/preserves expiration and caches to local SharedPreferences immediately for seamless offline access.
  static Future<void> unlockPackage(
    String packageId, {
    Duration duration = const Duration(days: 365),
    String? activationCode,
  }) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toUtc();
    final candidateExpires = now.add(duration);

    // 1. Dynamic Package Array Append without overwriting existing unlocked packages
    _unlockedPackages.add(packageId);

    // 2. Non-regressive Expiration logic: extend or preserve so adding a new package never prematurely expires active subjects
    if (_cachedExpiresAt == null || candidateExpires.isAfter(_cachedExpiresAt!)) {
      _cachedExpiresAt = candidateExpires;
      await prefs.setString(_expiresAtKey, candidateExpires.toIso8601String());
    }

    _cachedActivatedAt ??= now;
    _cachedCheckpoint = now;
    await prefs.setString(_activatedAtKey, _cachedActivatedAt!.toIso8601String());
    await prefs.setString(_checkpointKey, now.toIso8601String());
    await prefs.setStringList(_unlockedKey, _unlockedPackages.toList());
    await prefs.setString(_statusKey, 'active');
    if (activationCode != null && activationCode.isNotEmpty) {
      await prefs.setString('smartx_activation_code', activationCode);
    }
    _notifyListeners();
  }

  /// Convenient helper to unlock a specific grade + subject package (e.g. pkg_g12_mathematics, pkg_g9_physics)
  static Future<void> unlockSubject({
    required int grade,
    required String subject,
    Duration duration = const Duration(days: 365),
    String? activationCode,
  }) async {
    final pkgId = getSubjectPackageId(grade, subject);
    await unlockPackage(pkgId, duration: duration, activationCode: activationCode);
  }

  /// Silently validate session token and sync active subscriptions in background directly with `students` table
  static Future<void> validateAndSyncWithDatabase() async {
    try {
      await init();
      final bool isAuth = await CredentialAuthService.isAuthenticated();
      if (!isAuth) {
        if (_unlockedPackages.isNotEmpty) {
          await revokeSession();
        }
        return;
      }

      final sessionToken = await SessionService.getSessionToken();
      if (sessionToken.isEmpty) return;

      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number');

      if (phone != null && phone.isNotEmpty) {
        final cleanPhone = sanitizeEthiopianPhone(phone);
        final client = Supabase.instance.client;
        final resp = await client
            .from('students')
            .select('unlocked_packages, subscription_status, subscription_activated_at, subscription_expires_at, activation_code, is_active')
            .eq('phone_number', cleanPhone)
            .maybeSingle();

        if (resp != null) {
          final bool isActive = resp['is_active'] as bool? ?? true;
          if (isActive) {
            await applyStudentSubscriptionRecord(resp);
          } else {
            _unlockedPackages.clear();
            await prefs.setStringList(_unlockedKey, []);
            await prefs.setString(_statusKey, 'suspended');
            _notifyListeners();
          }
        }
      }
    } catch (e) {
      debugPrint('[SubscriptionService] Silent background sync notice: $e');
    }
  }

  /// Check if a specific package is unlocked
  static Future<bool> isPackageUnlocked(String packageId) async {
    await init();
    if (await isSubscriptionExpired()) return false;
    return _unlockedPackages.contains(packageId) ||
        _unlockedPackages.contains('all_inclusive') ||
        _unlockedPackages.contains('all_grades') ||
        _unlockedPackages.contains('pkg_all_grades') ||
        _unlockedPackages.contains('pkg_all_inclusive');
  }

  /// Check if a specific Grade package or subject is unlocked.
  /// Access Verification Rules:
  /// - Master all-inclusive pass (pkg_all_grades, all_grades, all_inclusive, pkg_all_inclusive)
  /// - Grade-wide pack (pkg_grade_$grade, grade_$grade, pkg_g$grade)
  /// - Specific subject package (pkg_g{grade}_{subject_slug})
  /// Access is solely governed by packages present in [unlocked_packages]
  /// and is NOT restricted by or tied to the student's default profile grade.
  static Future<bool> isGradeUnlocked(int grade, {String? subject}) async {
    await init();
    return isGradeUnlockedSync(grade, subject: subject);
  }

  /// Core Business Rule:
  /// Unit 1 is ALWAYS 100% FREE for all subjects and grades (Universal Trial mode).
  /// Unit 2+ requires an active package unlock or student subscription that is not expired.
  static Future<bool> isUnitAccessible(int grade, int unitNumber, {String? subject}) async {
    if (unitNumber <= 1) {
      return true; // Unit 1 is 100% FREE for all grades and subjects!
    }
    return isGradeUnlocked(grade, subject: subject);
  }

  /// Asynchronous check returning the set of unlocked packages after initialization
  static Future<Set<String>> getUnlockedPackages() async {
    await init();
    return Set.unmodifiable(_unlockedPackages);
  }

  /// Synchronous quick check for UI builds (uses cached in-memory set)
  static Set<String> getUnlockedPackagesSync() {
    return Set.unmodifiable(_unlockedPackages);
  }

  /// Synchronous check if a grade or subject is unlocked.
  /// Governed solely by packages in [_unlockedPackages], independent of user's registered grade.
  static bool isGradeUnlockedSync(int grade, {String? subject}) {
    if (isSubscriptionExpiredSync()) {
      return false;
    }

    // 1. Check all-inclusive / all-grades master subscriptions
    if (_unlockedPackages.contains('pkg_all_grades') ||
        _unlockedPackages.contains('all_grades') ||
        _unlockedPackages.contains('all_inclusive') ||
        _unlockedPackages.contains('pkg_all_inclusive') ||
        _unlockedPackages.contains('pkg_all_inclusive_g$grade') ||
        _unlockedPackages.contains('all')) {
      return true;
    }

    // 2. Check full grade package
    final String targetPkg = 'pkg_grade_$grade';
    if (_unlockedPackages.contains(targetPkg) ||
        _unlockedPackages.contains('grade_$grade') ||
        _unlockedPackages.contains('pkg_g$grade')) {
      return true;
    }

    // 3. Check individual subject package (e.g. pkg_g12_mathematics, pkg_g9_physics)
    if (subject != null && subject.trim().isNotEmpty) {
      final String slug = normalizeSubjectSlug(subject);
      final String canonicalSubjectPkg = 'pkg_g${grade}_$slug';
      if (_unlockedPackages.contains(canonicalSubjectPkg) ||
          _unlockedPackages.contains('pkg_grade_${grade}_$slug') ||
          _unlockedPackages.contains('pkg_${grade}_$slug') ||
          _unlockedPackages.contains('g${grade}_$slug') ||
          _unlockedPackages.contains(slug)) {
        return true;
      }
    }

    return false;
  }

  /// Synchronous check if full access (both video and PDF/notes) is unlocked
  static bool hasFullAccessSync({int? grade}) {
    if (isSubscriptionExpiredSync()) return false;
    if (_unlockedPackages.contains('pkg_all_grades') ||
        _unlockedPackages.contains('all_grades') ||
        _unlockedPackages.contains('all_inclusive') ||
        _unlockedPackages.contains('pkg_all_inclusive')) {
      return true;
    }
    if (grade != null) {
      if (_unlockedPackages.contains('pkg_grade_$grade') ||
          _unlockedPackages.contains('grade_$grade') ||
          _unlockedPackages.contains('pkg_all_inclusive_g$grade')) {
        return true;
      }
    }
    return false;
  }

  /// Synchronous check if Video Lessons are unlocked for a grade/subject
  static bool hasVideoAccessSync({int? grade, String? subject}) {
    if (isSubscriptionExpiredSync()) return false;
    if (hasFullAccessSync(grade: grade)) return true;

    // Check video-specific unlocked packages
    if (_unlockedPackages.contains('video_all') ||
        _unlockedPackages.contains('pkg_video_all') ||
        _unlockedPackages.contains('pkg_all_videos')) {
      return true;
    }

    if (grade != null) {
      if (_unlockedPackages.contains('pkg_video_grade_$grade') ||
          _unlockedPackages.contains('video_grade_$grade') ||
          _unlockedPackages.contains('pkg_video_g$grade')) {
        return true;
      }
    }

    if (grade != null && subject != null && subject.trim().isNotEmpty) {
      final slug = normalizeSubjectSlug(subject);
      if (_unlockedPackages.contains('pkg_g${grade}_${slug}_video') ||
          _unlockedPackages.contains('${slug}_video')) {
        return true;
      }
    }

    return isGradeUnlockedSync(grade ?? 0, subject: subject);
  }

  /// Synchronous check if PDF Short Notes, Worksheets, and Questions are unlocked
  static bool hasPdfAccessSync({int? grade, String? subject}) {
    if (isSubscriptionExpiredSync()) return false;
    if (hasFullAccessSync(grade: grade)) return true;

    // Check PDF/Short-note specific unlocked packages
    if (_unlockedPackages.contains('pdf_all') ||
        _unlockedPackages.contains('pkg_pdf_all') ||
        _unlockedPackages.contains('notes_all') ||
        _unlockedPackages.contains('pkg_notes_all')) {
      return true;
    }

    if (grade != null) {
      if (_unlockedPackages.contains('pkg_pdf_grade_$grade') ||
          _unlockedPackages.contains('pdf_grade_$grade') ||
          _unlockedPackages.contains('notes_grade_$grade') ||
          _unlockedPackages.contains('pkg_notes_g$grade')) {
        return true;
      }
    }

    if (grade != null && subject != null && subject.trim().isNotEmpty) {
      final slug = normalizeSubjectSlug(subject);
      if (_unlockedPackages.contains('pkg_g${grade}_${slug}_pdf') ||
          _unlockedPackages.contains('${slug}_pdf') ||
          _unlockedPackages.contains('${slug}_notes')) {
        return true;
      }
    }

    return isGradeUnlockedSync(grade ?? 0, subject: subject);
  }

  /// Check if a video unit is accessible (Unit 1 is free, Unit 2+ requires video or full subscription)
  static bool isVideoUnitAccessibleSync(int grade, int unitNumber, {String? subject}) {
    if (unitNumber <= 1) return true;
    return hasVideoAccessSync(grade: grade, subject: subject);
  }

  /// Check if a PDF short note / worksheet unit is accessible (Unit 1 is free, Unit 2+ requires PDF or full subscription)
  static bool isPdfUnitAccessibleSync(int grade, int unitNumber, {String? subject}) {
    if (unitNumber <= 1) return true;
    return hasPdfAccessSync(grade: grade, subject: subject);
  }

  /// Async check for video unit accessibility
  static Future<bool> isVideoUnitAccessible(int grade, int unitNumber, {String? subject}) async {
    if (unitNumber <= 1) return true;
    await init();
    return hasVideoAccessSync(grade: grade, subject: subject);
  }

  /// Async check for PDF unit accessibility
  static Future<bool> isPdfUnitAccessible(int grade, int unitNumber, {String? subject}) async {
    if (unitNumber <= 1) return true;
    await init();
    return hasPdfAccessSync(grade: grade, subject: subject);
  }

  /// Synchronous check if a specific unit is accessible
  static bool isUnitAccessibleSync(int grade, int unitNumber, {String? subject}) {
    if (unitNumber <= 1) {
      return true;
    }
    return isGradeUnlockedSync(grade, subject: subject);
  }

  /// Syncs subscriptions against `students` table using phone number and session token.
  static Future<bool> syncWithSupabase(String phoneNumber) async {
    final cleanPhone = sanitizeEthiopianPhone(phoneNumber);
    if (cleanPhone.isEmpty) return false;
    final altPhone = cleanPhone.startsWith('0') ? '+251${cleanPhone.substring(1)}' : cleanPhone;

    try {
      final supabase = Supabase.instance.client;
      final sessionToken = await SessionService.getSessionToken();
      final prefs = await SharedPreferences.getInstance();

      final response = await supabase
          .from('students')
          .select('unlocked_packages, subscription_status, subscription_activated_at, subscription_expires_at, activation_code, is_active')
          .or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone')
          .maybeSingle();

      if (response == null) return false;

      // 1. Account status check
      final bool isActive = response['is_active'] as bool? ?? true;
      if (!isActive) return false;

      // Track activation timestamp
      if (response['subscription_activated_at'] != null) {
        final actStr = response['subscription_activated_at'].toString();
        await prefs.setString(_activatedAtKey, actStr);
        _cachedActivatedAt = DateTime.tryParse(actStr);
      }

      if (response['activation_code'] != null) {
        await prefs.setString('smartx_activation_code', response['activation_code'].toString());
      }

      // 2. Expiration check (counting from activation)
      if (response['subscription_expires_at'] != null) {
        final expStr = response['subscription_expires_at'].toString();
        await prefs.setString(_expiresAtKey, expStr);
        final expiresAt = DateTime.tryParse(expStr);
        _cachedExpiresAt = expiresAt;
        if (isSubscriptionExpiredSync()) {
          debugPrint('[SubscriptionService] Subscription expired for $cleanPhone at $expStr');
          _unlockedPackages.clear();
          await prefs.setStringList(_unlockedKey, []);
          await prefs.setString(_statusKey, 'expired');
          _notifyListeners();
          return false;
        }
      } else {
        await prefs.remove(_expiresAtKey);
        _cachedExpiresAt = null;
      }

      // 3. Sync session token
      await SessionService.syncSessionTokenToSupabase(
        phoneNumber: cleanPhone,
        sessionToken: sessionToken,
      );

      // 4. Extract genuine unlocked packages
      final List<dynamic>? rawPkgs = response['unlocked_packages'] as List<dynamic>?;
      final List<String> pkgs = rawPkgs != null ? rawPkgs.map((e) => e.toString()).toList() : [];

      await setUnlockedPackages(pkgs, mergeExisting: true);
      await prefs.setString(_statusKey, response['subscription_status']?.toString() ?? 'active');
      return true;
    } catch (e) {
      debugPrint("[SubscriptionService] Supabase sync packages error: $e");
      return false;
    }
  }

  /// Checks subscription access with live sync verification
  static Future<bool> checkSubscriptionAccess({
    required int grade,
    required String subject,
    required int unitNumber,
  }) async {
    if (unitNumber <= 1) {
      return true; // Unit 1 is always 100% free trial!
    }

    await init();

    if (!await CredentialAuthService.isAuthenticated()) {
      return false;
    }

    if (await isSubscriptionExpired()) {
      return false;
    }

    if (isUnitAccessibleSync(grade, unitNumber, subject: subject)) {
      return true;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number') ?? '';
      if (phone.isEmpty) return false;

      final synced = await syncWithSupabase(phone);
      if (synced) {
        return isUnitAccessibleSync(grade, unitNumber, subject: subject);
      }
    } catch (e) {
      debugPrint('[SubscriptionService] checkSubscriptionAccess error: $e');
    }

    return false;
  }

  /// Returns the saved student phone number from local preferences
  static Future<String?> getSavedPhoneNumber() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number');
    } catch (_) {
      return null;
    }
  }

  /// Unlocks a specific grade package
  static Future<void> unlockGrade(int grade) async {
    await unlockPackage('pkg_grade_$grade');
  }

  /// Verifies if phone has legitimate access to packageId and enforces hardware device binding.
  static Future<DeviceBindingResult> syncWithSupabaseAndVerifyDevice(
    String phoneNumber, {
    String? packageId,
  }) async {
    final cleanPhone = sanitizeEthiopianPhone(phoneNumber);
    if (cleanPhone.isEmpty) {
      final currentDev = await DeviceService.getDeviceId();
      return DeviceBindingResult(
        status: DeviceBindingStatus.noSubscription,
        currentDeviceId: currentDev,
        message: 'ስልክ ቁጥር ባዶ መሆን አይችልም። / Phone number cannot be empty.',
      );
    }

    return await DeviceService.verifyAndBindSubscription(
      phoneNumber: cleanPhone,
      packageId: packageId ?? 'all_grades',
    );
  }

  /// Verifies student subscription directly in `students` table using Phone + Password
  static Future<StudentUpgradeResult> verifyAndUpgradeStudent({
    String? fullName,
    String? phoneNumber,
    String? name,
    String? phone,
    String? password,
  }) async {
    final cleanPhone = sanitizeEthiopianPhone(phoneNumber ?? phone ?? '');
    final cleanPassword = (password ?? '').trim();

    if (cleanPhone.isEmpty || cleanPhone.length < 9) {
      return const StudentUpgradeResult(
        isSuccess: false,
        message: 'እባክዎ ትክክለኛ ስልክ ቁጥር ያስገቡ። / Please enter a valid Ethiopian phone number.',
      );
    }

    // Rate Limiting Protection
    if (_lastFailedAttemptTime != null) {
      final diff = DateTime.now().difference(_lastFailedAttemptTime!);
      if (_failedAttemptsCount >= 5 && diff.inMinutes < 2) {
        final remainingSec = 120 - diff.inSeconds;
        return StudentUpgradeResult(
          isSuccess: false,
          message: 'የተደጋጋሚ ሙከራ ገደብ አልፏል። እባክዎ ከ $remainingSec ሰከንድ በኋላ በድጋሚ ይሞክሩ።',
        );
      } else if (diff.inMinutes >= 2) {
        _failedAttemptsCount = 0;
      }
    }

    try {
      final sessionToken = await SessionService.rotateSessionToken();
      final supabase = Supabase.instance.client;

      final altPhone = cleanPhone.startsWith('0') ? '+251${cleanPhone.substring(1)}' : cleanPhone;

      // Query `students` table directly with both formats
      final res = await supabase
          .from('students')
          .select('full_name, phone_number, grade, unlocked_packages, subscription_status, subscription_expires_at, is_active, password_hash, password_salt')
          .or('phone_number.eq.$cleanPhone,phone_number.eq.$altPhone')
          .maybeSingle();

      if (res == null) {
        _failedAttemptsCount++;
        _lastFailedAttemptTime = DateTime.now();
        return const StudentUpgradeResult(
          isSuccess: false,
          message: 'በዚህ ስልክ ቁጥር የተመዘገበ ተማሪ አልተገኘም። እባክዎ መጀመሪያ ይመዝገቡ። / Account not found. Please register first.',
        );
      }

      // Check Active Status
      final bool isActive = res['is_active'] as bool? ?? true;
      if (!isActive) {
        return const StudentUpgradeResult(
          isSuccess: false,
          message: 'ይህ መለያ በአስተዳዳሪው ታግዷል። እባክዎ አድሚኑን ያነጋግሩ (Contact Admin)።',
        );
      }

      // Check Password if provided and if record has password
      final dbHash = res['password_hash'] as String?;
      final dbSalt = res['password_salt'] as String?;
      if (cleanPassword.isNotEmpty && dbHash != null && dbHash.isNotEmpty && dbSalt != null && dbSalt.isNotEmpty) {
        final computed = CredentialAuthService.hashPassword(cleanPassword, dbSalt);
        if (computed != dbHash) {
          _failedAttemptsCount++;
          _lastFailedAttemptTime = DateTime.now();
          return const StudentUpgradeResult(
            isSuccess: false,
            message: 'የተሳሳተ የይለፍ ቃል አስገብተዋል። እባክዎ ደግመው ይሞክሩ። / Incorrect password.',
          );
        }
      }

      final studentNameFromDb = (res['full_name'] as String?)?.trim();
      final cleanName = (studentNameFromDb != null && studentNameFromDb.isNotEmpty)
          ? studentNameFromDb
          : (fullName ?? name ?? 'Student').trim();

      // Check Expiration
      if (res['subscription_expires_at'] != null) {
        final expiresAt = DateTime.tryParse(res['subscription_expires_at'].toString());
        if (expiresAt != null && DateTime.now().toUtc().isAfter(expiresAt.toUtc())) {
          return const StudentUpgradeResult(
            isSuccess: false,
            message: 'የደንበኝነት ምዝገባዎ ጊዜ አልቋል። እባክዎ ፈቃድዎን ያድሱ። / Subscription has expired.',
          );
        }
      }

      // Sync the active Session Token / UUID to the student's record in Supabase
      await SessionService.syncSessionTokenToSupabase(
        phoneNumber: cleanPhone,
        sessionToken: sessionToken,
        fullName: cleanName,
      );

      // Extract Legitimate Unlocked Packages
      final List<dynamic>? rawPkgs = res['unlocked_packages'] as List<dynamic>?;
      final List<String> pkgs = rawPkgs != null
          ? rawPkgs.map((e) => e.toString()).toList()
          : <String>[];

      if (pkgs.isEmpty) {
        return const StudentUpgradeResult(
          isSuccess: false,
          message: 'ስልክ ቁጥርዎ ተገኝቷል፤ ነገር ግን እስካሁን የተፈቀደ ንቁ የትምህርት ፓኬጅ የለም። እባክዎ መለያዎን ያረጋግጡ።',
        );
      }

      _failedAttemptsCount = 0;
      final int studentGrade = (res['grade'] as num?)?.toInt() ?? 12;

      // Apply unlocks locally
      await setUnlockedPackages(pkgs);

      // Persist student profile locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_fullName', cleanName);
      await prefs.setString('user_name', cleanName);
      await prefs.setString('user_phoneNumber', cleanPhone);
      await prefs.setString('phone_number', cleanPhone);
      await prefs.setInt('user_grade', studentGrade);
      await prefs.setBool('is_authenticated', true);
      await prefs.setString('smart_learn_session_token', sessionToken);

      if (res['subscription_expires_at'] != null) {
        final expStr = res['subscription_expires_at'].toString();
        await prefs.setString(_expiresAtKey, expStr);
        _cachedExpiresAt = DateTime.tryParse(expStr);
      } else {
        await prefs.remove(_expiresAtKey);
        _cachedExpiresAt = null;
      }

      return StudentUpgradeResult(
        isSuccess: true,
        message: 'እንኳን ደስ አለዎት! $cleanName፣ የትምህርት ፈቃድዎ በዚህ ስልክ ላይ በተሳካ ሁኔታ ተረጋግጦ ተከፍቷል!',
        studentName: cleanName,
        phoneNumber: cleanPhone,
        grade: studentGrade,
        unlockedPackages: pkgs,
        sessionToken: sessionToken,
      );
    } catch (e) {
      debugPrint('[SubscriptionService] verifyAndUpgradeStudent error: $e');
      return StudentUpgradeResult(
        isSuccess: false,
        message: 'የማረጋገጫ ስህተት አጋጥሟል: $e',
        rawError: e.toString(),
      );
    }
  }

  /// Sanitizes phone numbers to standard format (09..., 07..., 251...)
  static String sanitizeEthiopianPhone(String raw) {
    String p = raw.replaceAll(RegExp(r'[^0-9+]'), '').trim();
    if (p.startsWith('+251')) {
      p = '0${p.substring(4)}';
    } else if (p.startsWith('251')) {
      p = '0${p.substring(3)}';
    }
    return p;
  }
}

class StudentUpgradeResult {
  final bool isSuccess;
  final bool isDeviceMismatch;
  final String message;
  final String? studentName;
  final String? phoneNumber;
  final int? grade;
  final List<String>? unlockedPackages;
  final bool deviceBindingConfirmed;
  final String? sessionToken;
  final String? boundDeviceId;
  final String? rawError;

  const StudentUpgradeResult({
    required this.isSuccess,
    this.isDeviceMismatch = false,
    required this.message,
    this.studentName,
    this.phoneNumber,
    this.grade,
    this.unlockedPackages,
    this.deviceBindingConfirmed = true,
    this.sessionToken,
    this.boundDeviceId,
    this.rawError,
  });
}
