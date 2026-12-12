import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'credential_auth_service.dart';
import 'device_session_service.dart';

class SubscriptionService {
  static const String _unlockedKey = 'smartx_unlocked_packages';
  static const String _packageExpiriesKey = 'smartx_package_expiries_v1';
  static const String _activatedAtKey = 'smartx_subscription_activated_at';
  static const String _expiresAtKey = 'smartx_subscription_expires_at';
  static const String _checkpointKey = 'smartx_subscription_last_checkpoint';
  static const String _statusKey = 'smartx_subscription_status';
  static const String _isAdminKey = 'smartx_is_admin_flag';
  static Set<String> _unlockedPackages = {};
  static Map<String, DateTime> _packageExpiries = {};
  static bool _isLoaded = false;
  static bool _isAdmin = false;
  static DateTime? _cachedActivatedAt;
  static DateTime? _cachedExpiresAt;
  static DateTime? _cachedCheckpoint;
  static final List<VoidCallback> _listeners = [];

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
  static String normalizePackageId(String raw, {int? fallbackGrade}) {
    final trimmed = raw.trim().toLowerCase();
    if (trimmed.isEmpty) {
      if (fallbackGrade != null && [9, 10, 11, 12].contains(fallbackGrade)) {
        return 'pkg_grade_$fallbackGrade';
      }
      return '';
    }

    if (trimmed == 'pkg_all_grades' ||
        trimmed == 'all_grades' ||
        trimmed == 'all_inclusive' ||
        trimmed == 'pkg_all_inclusive' ||
        trimmed == 'all' ||
        trimmed.contains('vip') ||
        trimmed.contains('all_grades') ||
        trimmed.contains('all grades') ||
        trimmed.contains('9-12')) {
      return 'pkg_all_grades';
    }

    final bool looksLikeExam = trimmed.contains('exam') ||
        trimmed.contains('entrance') ||
        trimmed.contains('matric') ||
        trimmed == 'pkg_social_12' ||
        trimmed == 'pkg_natural_12';
    if (looksLikeExam) {
      if (trimmed.contains('social')) return 'pkg_exam_12_social';
      if (trimmed.contains('natural')) return 'pkg_exam_12_natural';
      return 'pkg_exam_12';
    }

    // One-unit packages: pkg_unit_g9_mathematics_u2(_note / _quiz)
    final unitMatch = RegExp(
      r'^(?:pkg_)?unit_g?(9|10|11|12)_([a-z0-9_]+)_u(\d+)(?:_(note|pdf|quiz))?$',
    ).firstMatch(trimmed);
    if (unitMatch != null) {
      final g = unitMatch.group(1)!;
      final slug = normalizeSubjectSlug(unitMatch.group(2)!);
      final u = unitMatch.group(3)!;
      final kind = unitMatch.group(4);
      if (kind == 'pdf' || kind == 'note') {
        return 'pkg_unit_g${g}_${slug}_u${u}_note';
      }
      if (kind == 'quiz') {
        return 'pkg_unit_g${g}_${slug}_u${u}_quiz';
      }
      return 'pkg_unit_g${g}_${slug}_u$u';
    }

    // Grade-wide split packages (Notes Only / Questions Only / Video Only)
    final splitGradeMatch = RegExp(
      r'^(?:pkg_)?(pdf|notes|quiz|questions|video)_(?:grade_|g)?(9|10|11|12)$',
    ).firstMatch(trimmed);
    if (splitGradeMatch != null) {
      final rawKind = splitGradeMatch.group(1)!;
      final g = splitGradeMatch.group(2)!;
      if (rawKind == 'pdf' || rawKind == 'notes') return 'pkg_pdf_grade_$g';
      if (rawKind == 'quiz' || rawKind == 'questions') return 'pkg_quiz_grade_$g';
      return 'pkg_video_grade_$g';
    }

    // Subject-specific split packages (e.g. pkg_g9_mathematics_pdf / pkg_g9_mathematics_quiz)
    final splitSubjMatch = RegExp(
      r'^(?:pkg_)?(?:grade_|g)?(9|10|11|12)_([a-z0-9_]+)_(pdf|notes|quiz|questions|video)$',
    ).firstMatch(trimmed);
    if (splitSubjMatch != null) {
      final g = splitSubjMatch.group(1)!;
      final slug = normalizeSubjectSlug(splitSubjMatch.group(2)!);
      final rawKind = splitSubjMatch.group(3)!;
      if (rawKind == 'pdf' || rawKind == 'notes') return 'pkg_g${g}_${slug}_pdf';
      if (rawKind == 'quiz' || rawKind == 'questions') return 'pkg_g${g}_${slug}_quiz';
      return 'pkg_g${g}_${slug}_video';
    }

    if (trimmed.contains('video') ||
        trimmed.contains('pdf') ||
        trimmed.contains('notes') ||
        trimmed.contains('quiz')) {
      return trimmed;
    }

    final subjMatch = RegExp(
      r'^(?:pkg_)?(?:grade_|g)?(9|10|11|12)[_\s-]+([a-z][a-z0-9_]+)$',
    ).firstMatch(trimmed);
    if (subjMatch != null) {
      final g = int.parse(subjMatch.group(1)!);
      final rawSubj = subjMatch.group(2)!;
      if (rawSubj != 'exam' && rawSubj != 'mode') {
        final slug = normalizeSubjectSlug(rawSubj);
        return 'pkg_g${g}_$slug';
      }
    }

    final gradeMatch = RegExp(
      r'^(?:pkg_)?(?:grade|g)[_\s-]?(9|10|11|12)$',
    ).firstMatch(trimmed);
    if (gradeMatch != null) {
      return 'pkg_grade_${gradeMatch.group(1)}';
    }

    if (fallbackGrade != null &&
        [9, 10, 11, 12].contains(fallbackGrade) &&
        (trimmed == 'all_subjects' ||
            trimmed == 'all subjects' ||
            trimmed == 'receipt submission' ||
            trimmed.contains('full grade') ||
            trimmed.contains('grade $fallbackGrade'))) {
      return 'pkg_grade_$fallbackGrade';
    }

    return trimmed;
  }

static Future<void> revokeSession() async {
    _unlockedPackages.clear();
    _packageExpiries.clear();
    _isAdmin = false;
    _cachedActivatedAt = null;
    _cachedExpiresAt = null;
    _cachedCheckpoint = null;
    _isLoaded = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_unlockedKey);
      await prefs.remove(_packageExpiriesKey);
      await prefs.remove(_activatedAtKey);
      await prefs.remove(_expiresAtKey);
      await prefs.remove(_checkpointKey);
      await prefs.remove(_isAdminKey);
      await prefs.remove('smartx_activation_code');
      await prefs.remove('is_demo_reviewer_account');
      await prefs.setString(_statusKey, 'revoked');
    } catch (e) {
      debugPrint('[SubscriptionService] revokeSession notice: $e');
    }
    _notifyListeners();
  }

  static Future<void> init() async {
    if (_isLoaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool isAuth = prefs.getBool('is_authenticated') ?? false;
      final String? sessionToken = prefs.getString('smart_learn_session_token');

      if (!isAuth || sessionToken == null || sessionToken.isEmpty) {
        _unlockedPackages.clear();
        _packageExpiries.clear();
        _isAdmin = false;
        _cachedActivatedAt = null;
        _cachedExpiresAt = null;
        _cachedCheckpoint = null;
        await prefs.remove(_unlockedKey);
        await prefs.remove(_packageExpiriesKey);
        await prefs.remove(_isAdminKey);
        _isLoaded = true;
        return;
      }

      _isAdmin = prefs.getBool(_isAdminKey) ?? false;

      final List<String>? savedList = prefs.getStringList(_unlockedKey);
      if (savedList != null) {
        _unlockedPackages = savedList.map((e) => normalizePackageId(e)).toSet();
      }

      final String? expMapRaw = prefs.getString(_packageExpiriesKey);
      if (expMapRaw != null && expMapRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(expMapRaw) as Map<String, dynamic>;
          _packageExpiries.clear();
          decoded.forEach((k, v) {
            final dt = DateTime.tryParse(v.toString());
            if (dt != null) {
              _packageExpiries[normalizePackageId(k)] = dt.toUtc();
            }
          });
        } catch (_) {}
      }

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
        _cachedExpiresAt = DateTime.tryParse(expStr);
      }

      // Prune expired packages only; keep any active per-package entitlements
      if (_isClockTamperedSync()) {
        _unlockedPackages.clear();
        _packageExpiries.clear();
        await prefs.setStringList(_unlockedKey, []);
        await prefs.setString(_statusKey, 'expired');
      } else {
        final now = DateTime.now().toUtc();
        _cachedCheckpoint = now;
        await prefs.setString(_checkpointKey, now.toIso8601String());

        _unlockedPackages.removeWhere((pkg) => !isPackageActiveSync(pkg));
        await prefs.setStringList(_unlockedKey, _unlockedPackages.toList());
        await prefs.setString(
          _statusKey,
          _unlockedPackages.isNotEmpty ? 'active' : 'expired',
        );
      }

      _isLoaded = true;
    } catch (e) {
      debugPrint("[SubscriptionService] Init error: $e");
    }
  }

  static bool _isClockTamperedSync() {
    final now = DateTime.now().toUtc();
    if (_cachedActivatedAt != null &&
        now.isBefore(_cachedActivatedAt!.toUtc())) {
      return true;
    }
    if (_cachedCheckpoint != null &&
        now.add(const Duration(minutes: 2)).isBefore(_cachedCheckpoint!.toUtc())) {
      return true;
    }
    return false;
  }

  /// Checks whether a specific package ID is currently unlocked and NOT expired.
  static bool isPackageActiveSync(String rawPackageId) {
    final pkgId = normalizePackageId(rawPackageId);
    if (pkgId.isEmpty || !_unlockedPackages.contains(pkgId)) {
      return false;
    }
    if (_isClockTamperedSync()) {
      return false;
    }
    final now = DateTime.now().toUtc();
    final perPkgExp = _packageExpiries[pkgId];
    if (perPkgExp != null) {
      return !now.isAfter(perPkgExp.toUtc());
    }
    if (_cachedExpiresAt != null) {
      return !now.isAfter(_cachedExpiresAt!.toUtc());
    }
    return true;
  }

  static bool _hasAnyActivePackageSync(Iterable<String> candidates) {
    for (final id in candidates) {
      if (isPackageActiveSync(id)) return true;
    }
    return false;
  }

  static DateTime? getPackageExpirySync(String rawPackageId) {
    final pkgId = normalizePackageId(rawPackageId);
    return _packageExpiries[pkgId] ?? _cachedExpiresAt;
  }

  static bool isSubscriptionExpiredSync() {
    if (_isClockTamperedSync()) return true;
    if (_unlockedPackages.isNotEmpty) {
      for (final pkg in _unlockedPackages) {
        if (isPackageActiveSync(pkg)) return false;
      }
      return true;
    }
    if (_cachedExpiresAt != null) {
      return DateTime.now().toUtc().isAfter(_cachedExpiresAt!.toUtc());
    }
    return false;
  }

  static Future<bool> isSubscriptionExpired() async {
    await init();
    return isSubscriptionExpiredSync();
  }

  static Future<void> _persistExpiries(SharedPreferences prefs) async {
    final map = <String, String>{};
    _packageExpiries.forEach((k, v) {
      map[k] = v.toUtc().toIso8601String();
    });
    await prefs.setString(_packageExpiriesKey, jsonEncode(map));
  }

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

    final normalizedPackages = packages
        .map((p) => normalizePackageId(p))
        .where((p) => p.isNotEmpty)
        .toSet();
    if (mergeExisting) {
      _unlockedPackages.addAll(normalizedPackages);
    } else {
      _unlockedPackages = normalizedPackages;
      _packageExpiries.clear();
    }

    for (final pkg in normalizedPackages) {
      final currentExp = _packageExpiries[pkg];
      if (currentExp == null || candidateExpires.isAfter(currentExp)) {
        _packageExpiries[pkg] = candidateExpires;
      }
    }

    if (_cachedExpiresAt == null || candidateExpires.isAfter(_cachedExpiresAt!)) {
      _cachedExpiresAt = candidateExpires;
    }

    await prefs.setString(_activatedAtKey, _cachedActivatedAt!.toIso8601String());
    await prefs.setString(_expiresAtKey, _cachedExpiresAt!.toIso8601String());
    await prefs.setString(_checkpointKey, now.toIso8601String());
    await prefs.setStringList(_unlockedKey, _unlockedPackages.toList());
    await _persistExpiries(prefs);
    await prefs.setString(_statusKey, 'active');
    if (activationCode != null && activationCode.isNotEmpty) {
      await prefs.setString('smartx_activation_code', activationCode);
    }
    _notifyListeners();
  }

  static Future<DateTime?> getSubscriptionExpiresAt() async {
    await init();
    try {
      DateTime? latest;
      for (final dt in _packageExpiries.values) {
        if (latest == null || dt.isAfter(latest)) latest = dt;
      }
      if (latest != null) return latest;
      final prefs = await SharedPreferences.getInstance();
      final String? expStr = prefs.getString(_expiresAtKey);
      if (expStr != null && expStr.isNotEmpty) {
        return DateTime.tryParse(expStr);
      }
    } catch (_) {}
    return null;
  }

  static Future<int?> getRemainingMinutes() async {
    final exp = await getSubscriptionExpiresAt();
    if (exp == null) return null;
    final diff = exp.difference(DateTime.now().toUtc()).inMinutes;
    return diff > 0 ? diff : 0;
  }

  static Future<void> setUnlockedPackages(List<String> packages,
      {bool mergeExisting = false}) async {
    await init();
    final normalized = packages
        .map((p) => normalizePackageId(p))
        .where((p) => p.isNotEmpty)
        .toSet();
    if (mergeExisting) {
      _unlockedPackages.addAll(normalized);
    } else {
      _unlockedPackages = normalized;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_unlockedKey, _unlockedPackages.toList());
    _notifyListeners();
  }

  /// Applies unlocked packages & per-package expirations directly from Database (`students` / `entitlements`).
  static Future<void> applyStudentSubscriptionRecord(
      Map<String, dynamic> record) async {
    await init();
    final prefs = await SharedPreferences.getInstance();

    final List<dynamic>? rawPkgs = record['unlocked_packages'] as List<dynamic>?;
    List<String> pkgs = [];
    if (rawPkgs != null) {
      pkgs = rawPkgs
          .map((e) => normalizePackageId(e.toString()))
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
    }
    _unlockedPackages = pkgs.toSet();

    final dynamic rawActivatedAt =
        record['subscription_activated_at'] ?? record['activated_at'];
    if (rawActivatedAt != null && rawActivatedAt.toString().trim().isNotEmpty) {
      final actStr = rawActivatedAt.toString();
      _cachedActivatedAt = DateTime.tryParse(actStr);
      await prefs.setString(_activatedAtKey, actStr);
    } else {
      _cachedActivatedAt = null;
      await prefs.remove(_activatedAtKey);
    }

    // Parse per-package expirations from DB JSONB (`package_expiries`) if present
    _packageExpiries.clear();
    dynamic rawPkgExp = record['package_expiries'];
    if (rawPkgExp is String && rawPkgExp.trim().startsWith('{')) {
      try {
        rawPkgExp = jsonDecode(rawPkgExp);
      } catch (_) {}
    }
    if (rawPkgExp is Map) {
      rawPkgExp.forEach((k, v) {
        final dt = DateTime.tryParse(v?.toString() ?? '');
        final normKey = normalizePackageId(k.toString());
        if (dt != null && normKey.isNotEmpty) {
          _packageExpiries[normKey] = dt.toUtc();
          _unlockedPackages.add(normKey);
        }
      });
    }

    // Fallback global expiration (minutes or days from DB)
    final dynamic rawExpiresAt =
        record['subscription_expires_at'] ?? record['expires_at'];
    if (rawExpiresAt != null && rawExpiresAt.toString().trim().isNotEmpty) {
      final expStr = rawExpiresAt.toString();
      _cachedExpiresAt = DateTime.tryParse(expStr);
      await prefs.setString(_expiresAtKey, expStr);
    } else if (record['duration_minutes'] != null && _cachedActivatedAt != null) {
      final int mins = (record['duration_minutes'] as num).toInt();
      final expDate = _cachedActivatedAt!.add(Duration(minutes: mins));
      _cachedExpiresAt = expDate;
      await prefs.setString(_expiresAtKey, expDate.toIso8601String());
    } else if (record['duration_days'] != null && _cachedActivatedAt != null) {
      final int days = (record['duration_days'] as num).toInt();
      final expDate = _cachedActivatedAt!.add(Duration(days: days));
      _cachedExpiresAt = expDate;
      await prefs.setString(_expiresAtKey, expDate.toIso8601String());
    } else {
      _cachedExpiresAt = null;
      await prefs.remove(_expiresAtKey);
    }

    if (prefs.getBool('is_demo_reviewer_account') == true) {
      if (!_unlockedPackages.contains('pkg_all_grades')) {
        await applyActiveSubscription(
          packages: CredentialAuthService.demoAllPackages,
          duration: const Duration(days: 365),
          mergeExisting: false,
        );
      }
      return;
    }

    final bool dbAdmin = record['is_admin'] == true;
    _isAdmin = dbAdmin;
    await prefs.setBool(_isAdminKey, dbAdmin);

    final now = DateTime.now().toUtc();
    _cachedCheckpoint = now;
    await prefs.setString(_checkpointKey, now.toIso8601String());

    _unlockedPackages.removeWhere((pkg) => !isPackageActiveSync(pkg));
    await prefs.setStringList(_unlockedKey, _unlockedPackages.toList());
    await _persistExpiries(prefs);

    if (_unlockedPackages.isEmpty && _cachedExpiresAt != null) {
      await prefs.setString(_statusKey, 'expired');
    } else if (_unlockedPackages.isNotEmpty) {
      await prefs.setString(_statusKey, 'active');
    } else {
      await prefs.setString(_statusKey, 'free');
    }

    _notifyListeners();
  }

  static Future<void> unlockPackage(
    String packageId, {
    Duration duration = const Duration(days: 365),
    String? activationCode,
  }) async {
    await init();
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toUtc();
    final candidateExpires = now.add(duration);

    final canonicalId = normalizePackageId(packageId);
    if (canonicalId.isNotEmpty) {
      _unlockedPackages.add(canonicalId);
      final currentPkgExp = _packageExpiries[canonicalId];
      if (currentPkgExp == null || candidateExpires.isAfter(currentPkgExp)) {
        _packageExpiries[canonicalId] = candidateExpires;
      }
    }

    if (_cachedExpiresAt == null || candidateExpires.isAfter(_cachedExpiresAt!)) {
      _cachedExpiresAt = candidateExpires;
      await prefs.setString(_expiresAtKey, candidateExpires.toIso8601String());
    }

    _cachedActivatedAt ??= now;
    _cachedCheckpoint = now;
    await prefs.setString(_activatedAtKey, _cachedActivatedAt!.toIso8601String());
    await prefs.setString(_checkpointKey, now.toIso8601String());
    await prefs.setStringList(_unlockedKey, _unlockedPackages.toList());
    await _persistExpiries(prefs);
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
    final normalized = packages
        .map((p) => normalizePackageId(p))
        .where((p) => p.isNotEmpty)
        .toSet();
    if (mergeExisting) {
      _unlockedPackages.addAll(normalized);
    } else {
      _unlockedPackages = normalized;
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

    // 1. Unlocked Packages Array (canonicalized Strings)
    final List<dynamic>? rawPkgs = record['unlocked_packages'] as List<dynamic>?;
    List<String> pkgs = [];
    if (rawPkgs != null) {
      pkgs = rawPkgs
          .map((e) => normalizePackageId(e.toString()))
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
    }
    _unlockedPackages = pkgs.toSet();
    await prefs.setStringList(_unlockedKey, pkgs);

    // 2. Activated At
    final dynamic rawActivatedAt =
        record['subscription_activated_at'] ?? record['activated_at'];
    if (rawActivatedAt != null && rawActivatedAt.toString().trim().isNotEmpty) {
      final actStr = rawActivatedAt.toString();
      _cachedActivatedAt = DateTime.tryParse(actStr);
      await prefs.setString(_activatedAtKey, actStr);
    } else {
      _cachedActivatedAt = null;
      await prefs.remove(_activatedAtKey);
    }

    // 3. Expiration At
    final dynamic rawExpiresAt =
        record['subscription_expires_at'] ?? record['expires_at'];
    if (rawExpiresAt != null && rawExpiresAt.toString().trim().isNotEmpty) {
      final expStr = rawExpiresAt.toString();
      _cachedExpiresAt = DateTime.tryParse(expStr);
      await prefs.setString(_expiresAtKey, expStr);
    } else if (record['duration_days'] != null && _cachedActivatedAt != null) {
      final int days = (record['duration_days'] as num).toInt();
      final expDate = _cachedActivatedAt!.add(Duration(days: days));
      _cachedExpiresAt = expDate;
      await prefs.setString(_expiresAtKey, expDate.toIso8601String());
    } else {
      _cachedExpiresAt = null;
      await prefs.remove(_expiresAtKey);
    }
     final prefsCheck = await SharedPreferences.getInstance();
      if (prefsCheck.getBool('is_demo_reviewer_account') == true) {
        if (!_unlockedPackages.contains('pkg_all_grades')) {
          await applyActiveSubscription(
            packages: CredentialAuthService.demoAllPackages,
            duration: const Duration(days: 365),
            mergeExisting: false,
          );
        }
        return;
      }
    // 4. Cache DB-backed admin flag
    final bool dbAdmin = record['is_admin'] == true;
    _isAdmin = dbAdmin;
    await prefs.setBool(_isAdminKey, dbAdmin);

    // 5. Refresh checkpoint and update status cleanly
    final now = DateTime.now().toUtc();
    _cachedCheckpoint = now;
    await prefs.setString(_checkpointKey, now.toIso8601String());

    if (isSubscriptionExpiredSync()) {
      _unlockedPackages.clear();
      await prefs.setStringList(_unlockedKey, []);
      await prefs.setString(_statusKey, 'expired');
    } else if (pkgs.isNotEmpty) {
      await prefs.setString(_statusKey, 'active');
    } else {
      await prefs.setString(_statusKey, 'free');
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
    final canonicalId = normalizePackageId(packageId);
    if (canonicalId.isNotEmpty) {
      _unlockedPackages.add(canonicalId);
    }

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

  /// Silently validate session token and sync active subscriptions via server-side RPC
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

      final prefs = await SharedPreferences.getInstance();
      final phone = prefs.getString('user_phoneNumber') ?? prefs.getString('phone_number');

      if (phone != null && phone.isNotEmpty) {
        final validation = await SessionService.validateActiveSession(phone);
        if (validation.status == SessionValidationStatus.accountSuspended) {
          _unlockedPackages.clear();
          await prefs.setStringList(_unlockedKey, []);
          await prefs.setString(_statusKey, 'suspended');
          _notifyListeners();
          return;
        }
        if (validation.status == SessionValidationStatus.supersededByNewLogin) {
          await revokeSession();
          return;
        }
        if (validation.isValid && validation.studentData != null) {
          await applyStudentSubscriptionRecord(validation.studentData!);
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

  /// Synchronous check for Grade 12 Entrance Exam (Exam Mode) access.
  /// Unlocks for stream-specific (`pkg_exam_12_social` / `pkg_exam_12_natural`),
  /// combined (`pkg_exam_12`), full Grade 12 (`pkg_grade_12`), or All-Grades VIP (`pkg_all_grades`).
  static bool hasExamMode12AccessSync({String? stream}) {
    if (isSubscriptionExpiredSync()) return false;
    for (final raw in _unlockedPackages) {
      final pkg = normalizePackageId(raw);
      if (pkg == 'pkg_exam_12' || pkg == 'pkg_grade_12' || pkg == 'pkg_all_grades') {
        return true;
      }
      if (stream != null && stream.trim().isNotEmpty) {
        final s = stream.trim().toLowerCase();
        if (s == 'social' && pkg == 'pkg_exam_12_social') return true;
        if (s == 'natural' && pkg == 'pkg_exam_12_natural') return true;
      }
    }
    return isGradeUnlockedSync(12);
  }

  /// Synchronous check whether the student has ANY Grade 12 Exam Mode access
  /// (either Natural-only, Social-only, combined `pkg_exam_12`, `pkg_grade_12`, or `pkg_all_grades`).
  static bool hasAnyExamMode12AccessSync() {
    return hasExamMode12AccessSync(stream: 'Natural') ||
        hasExamMode12AccessSync(stream: 'Social');
  }

  /// Whether the currently logged-in student holds database admin privileges
  static bool isAdminSync() => _isAdmin;

  static Future<bool> isAdmin() async {
    await init();
    return _isAdmin;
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

  /// Syncs subscriptions against Supabase via server-side `validate_student_session` RPC.
  static Future<bool> syncWithSupabase(String phoneNumber) async {
    final cleanPhone = sanitizeEthiopianPhone(phoneNumber);
    if (cleanPhone.isEmpty) return false;
    final prefsCheck = await SharedPreferences.getInstance();
    if (prefsCheck.getBool('is_demo_reviewer_account') == true ||
        CredentialAuthService.demoReviewerAccounts.containsKey(cleanPhone)) {
      await applyActiveSubscription(
        packages: CredentialAuthService.demoAllPackages,
        duration: const Duration(days: 365),
        mergeExisting: false,
      );
      return true;
    }
    try {
      final validation = await SessionService.validateActiveSession(cleanPhone);
      if (!validation.isValid || validation.studentData == null) {
        return false;
      }

      await applyStudentSubscriptionRecord(validation.studentData!);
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

  /// Verifies student subscription via strict server-side Phone + Password login & single-device lock.
  static Future<StudentUpgradeResult> verifyAndUpgradeStudent({
    String? fullName,
    String? phoneNumber,
    String? name,
    String? phone,
    String? password,
    String languageCode = 'en',
  }) async {
    final bool isAm = languageCode == 'am';
    final cleanPhone = sanitizeEthiopianPhone(phoneNumber ?? phone ?? '');
    final cleanPassword = (password ?? '').trim();

    if (cleanPhone.isEmpty || cleanPhone.length < 9) {
      return StudentUpgradeResult(
        isSuccess: false,
        authStatus: CredentialAuthStatus.validationError,
        message: isAm
            ? 'እባክዎ ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ።'
            : 'Please enter a valid Ethiopian phone number.',
      );
    }

    if (cleanPassword.isEmpty) {
      return StudentUpgradeResult(
        isSuccess: false,
        authStatus: CredentialAuthStatus.validationError,
        message: isAm
            ? 'እባክዎ የይለፍ ቃልዎን (Password) ያስገቡ።'
            : 'Please enter your password.',
      );
    }

    final authRes = await CredentialAuthService.loginWithPhoneAndPassword(
      phoneNumber: cleanPhone,
      password: cleanPassword,
      fullName: fullName ?? name,
      languageCode: languageCode,
    );

    if (authRes.status == CredentialAuthStatus.alreadyActiveOnOtherDevice) {
      return const StudentUpgradeResult(
        isSuccess: false,
        isDeviceMismatch: true,
        authStatus: CredentialAuthStatus.alreadyActiveOnOtherDevice,
        message: CredentialAuthService.deviceBlockedMessage,
      );
    }

    if (!authRes.isSuccess) {
      return StudentUpgradeResult(
        isSuccess: false,
        authStatus: authRes.status,
        message: authRes.message ??
            (isAm ? 'መግባት አልተቻለም። እባክዎ እንደገና ይሞክሩ።' : 'Login verification failed.'),
      );
    }

    if (authRes.unlockedPackages.isEmpty) {
      return StudentUpgradeResult(
        isSuccess: true,
        authStatus: CredentialAuthStatus.success,
        message: authRes.packageUpdateMessage ??
            (isAm
                ? 'በተሳካ ሁኔታ ገብተዋል!'
                : 'Signed in! All learning packages are up to date.'),
        studentName: authRes.studentName,
        phoneNumber: authRes.phoneNumber,
        unlockedPackages: const [],
        sessionToken: authRes.sessionToken,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final int studentGrade = prefs.getInt('user_grade') ?? 12;

    return StudentUpgradeResult(
      isSuccess: true,
      authStatus: CredentialAuthStatus.success,
      message: isAm
          ? 'እንኳን ደህና መጡ ${authRes.studentName ?? 'ተማሪ'}! ${authRes.unlockedPackages.length} የተከፈቱ ፓኬጆች ተመሳስለዋል።'
          : 'Welcome back, ${authRes.studentName ?? 'Student'}! ${authRes.unlockedPackages.length} unlocked package(s) synced to this device.',
      studentName: authRes.studentName,
      phoneNumber: authRes.phoneNumber,
      grade: studentGrade,
      unlockedPackages: authRes.unlockedPackages,
      sessionToken: authRes.sessionToken,
    );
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
  final CredentialAuthStatus? authStatus;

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
    this.authStatus,
  });
}
