import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'credential_auth_service.dart';
import 'device_session_service.dart';
import 'supabase_failover_service.dart';
import 'offline_manager.dart';

class SubscriptionService {
  static const String _unlockedKey = 'smartx_unlocked_packages';
  static const String _packageExpiriesKey = 'smartx_package_expiries_v1';
  static const String _pendingPackagesKey = 'smartx_pending_packages_v1';
  static const String _activatedAtKey = 'smartx_subscription_activated_at';
  static const String _expiresAtKey = 'smartx_subscription_expires_at';
  static const String _checkpointKey = 'smartx_subscription_last_checkpoint';
  static const String _statusKey = 'smartx_subscription_status';
  static const String _isAdminKey = 'smartx_is_admin_flag';
  static const String _serverOffsetKey = 'smartx_server_offset_ms';
  static Duration _serverOffset = Duration.zero;
  static bool _isActivating = false;

  /// Trusted "now": device clock corrected by the last server time we saw.
  static DateTime _nowUtc() => DateTime.now().toUtc().add(_serverOffset);
  static Set<String> _unlockedPackages = {};
  static final Map<String, DateTime> _packageExpiries = {};
  static final Map<String, Map<String, dynamic>> _pendingPackages = {};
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

  static Timer? _expiryTimer;

  /// Wakes listeners when the next package expires, so it locks on its own.
  static void _scheduleExpiry() {
    _expiryTimer?.cancel();
    final now = _nowUtc();
    final upcoming = [
      ..._packageExpiries.values,
      if (_cachedExpiresAt != null) _cachedExpiresAt!,
    ].where((e) => e.toUtc().isAfter(now)).toList()
      ..sort();
    if (upcoming.isEmpty) return;
    var wait =
        upcoming.first.toUtc().difference(now) + const Duration(seconds: 1);
    if (wait > const Duration(days: 1)) wait = const Duration(days: 1);
    _expiryTimer = Timer(wait, _notifyListeners);
  }

  static void _notifyListeners() {
    _scheduleExpiry();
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

  /// One-unit package ID, e.g. pkg_unit_g9_mathematics_u2 (notes + quiz + video
  /// of that single unit). Split forms add _note / _quiz / _video.
  static String getUnitPackageId(int grade, String subject, int unitNumber) {
    final slug = normalizeSubjectSlug(subject);
    return 'pkg_unit_g${grade}_${slug}_u$unitNumber';
  }

  static List<String> _unitPackageIds(
      int grade, String subject, int unitNumber, String kind) {
    final base = getUnitPackageId(grade, subject, unitNumber);
    return [base, '${base}_$kind'];
  }

  /// Get standard grade package ID
  static String getGradePackageId(int grade) {
    return 'pkg_grade_$grade';
  }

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

    // One-unit packages: pkg_unit_g9_mathematics_u2_note / _quiz
    final unitMatch = RegExp(
      r'^(?:pkg_)?unit_g?(9|10|11|12)_([a-z0-9_]+)_u(\d+)(?:_(note|notes|pdf|quiz|questions|video))?$',
    ).firstMatch(trimmed);
    if (unitMatch != null) {
      final g = unitMatch.group(1)!;
      final slug = normalizeSubjectSlug(unitMatch.group(2)!);
      final u = unitMatch.group(3)!;
      final kind = unitMatch.group(4);
      if (kind == 'pdf' || kind == 'note' || kind == 'notes') {
        return 'pkg_unit_g${g}_${slug}_u${u}_note';
      }
      if (kind == 'quiz' || kind == 'questions') {
        return 'pkg_unit_g${g}_${slug}_u${u}_quiz';
      }
      if (kind == 'video') {
        return 'pkg_unit_g${g}_${slug}_u${u}_video';
      }
      return 'pkg_unit_g${g}_${slug}_u$u';
    }

    // Global split packages (all grades)
    if (trimmed == 'pkg_note_all' ||
        trimmed == 'pkg_notes_all' ||
        trimmed == 'notes_all' ||
        trimmed == 'pkg_pdf_all' ||
        trimmed == 'pdf_all') {
      return 'pkg_note_all';
    }
    if (trimmed == 'pkg_quiz_all' ||
        trimmed == 'quiz_all' ||
        trimmed == 'pkg_questions_all' ||
        trimmed == 'questions_all') {
      return 'pkg_quiz_all';
    }

    // Grade-wide split packages (prefix form: pkg_pdf_grade_9, pkg_quiz_grade_9)
    final splitGradePrefix = RegExp(
      r'^(?:pkg_)?(pdf|note|notes|quiz|questions|video)_(?:grade_|g)?(9|10|11|12)$',
    ).firstMatch(trimmed);
    if (splitGradePrefix != null) {
      final rawKind = splitGradePrefix.group(1)!;
      final g = splitGradePrefix.group(2)!;
      if (rawKind == 'pdf' || rawKind == 'note' || rawKind == 'notes') {
        return 'pkg_grade_${g}_note';
      }
      if (rawKind == 'quiz' || rawKind == 'questions') {
        return 'pkg_grade_${g}_quiz';
      }
      return 'pkg_video_grade_$g';
    }

    // Grade-wide split packages (suffix form: pkg_grade_9_note, pkg_grade_9_quiz)
    final splitGradeSuffix = RegExp(
      r'^(?:pkg_)?(?:grade_|g)(9|10|11|12)_(pdf|note|notes|quiz|questions|video)$',
    ).firstMatch(trimmed);
    if (splitGradeSuffix != null) {
      final g = splitGradeSuffix.group(1)!;
      final rawKind = splitGradeSuffix.group(2)!;
      if (rawKind == 'pdf' || rawKind == 'note' || rawKind == 'notes') {
        return 'pkg_grade_${g}_note';
      }
      if (rawKind == 'quiz' || rawKind == 'questions') {
        return 'pkg_grade_${g}_quiz';
      }
      return 'pkg_video_grade_$g';
    }

    // Subject-specific split packages (e.g. pkg_g9_mathematics_note / pkg_g9_mathematics_quiz)
    final splitSubjMatch = RegExp(
      r'^(?:pkg_)?(?:grade_|g)?(9|10|11|12)_([a-z0-9_]+)_(pdf|note|notes|quiz|questions|video)$',
    ).firstMatch(trimmed);
    if (splitSubjMatch != null) {
      final g = splitSubjMatch.group(1)!;
      final slug = normalizeSubjectSlug(splitSubjMatch.group(2)!);
      final rawKind = splitSubjMatch.group(3)!;
      if (rawKind == 'pdf' || rawKind == 'note' || rawKind == 'notes') {
        return 'pkg_g${g}_${slug}_note';
      }
      if (rawKind == 'quiz' || rawKind == 'questions') {
        return 'pkg_g${g}_${slug}_quiz';
      }
      return 'pkg_g${g}_${slug}_video';
    }

    if (trimmed.contains('video') ||
        trimmed.contains('pdf') ||
        trimmed.contains('note') ||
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
    _pendingPackages.clear();
    _isAdmin = false;
    _cachedActivatedAt = null;
    _cachedExpiresAt = null;
    // NOTE: _cachedCheckpoint / _serverOffset are kept on purpose so that a
    // logout + clock rollback + login cannot re-open an expired package.
    _isLoaded = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_unlockedKey);
      await prefs.remove(_packageExpiriesKey);
      await prefs.remove(_pendingPackagesKey);
      await prefs.remove(_activatedAtKey);
      await prefs.remove(_expiresAtKey);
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

      // Clock guard data survives logout.
      final String? hardCheck = prefs.getString(_checkpointKey);
      if (hardCheck != null && hardCheck.isNotEmpty) {
        _cachedCheckpoint = DateTime.tryParse(hardCheck);
      }
      _serverOffset =
          Duration(milliseconds: prefs.getInt(_serverOffsetKey) ?? 0);

      if (!isAuth || sessionToken == null || sessionToken.isEmpty) {
        _unlockedPackages.clear();
        _packageExpiries.clear();
        _pendingPackages.clear();
        _isAdmin = false;
        _cachedActivatedAt = null;
        _cachedExpiresAt = null;
        await prefs.remove(_unlockedKey);
        await prefs.remove(_packageExpiriesKey);
        await prefs.remove(_pendingPackagesKey);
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

      final String? pendingRaw = prefs.getString(_pendingPackagesKey);
      if (pendingRaw != null && pendingRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(pendingRaw) as Map<String, dynamic>;
          _pendingPackages.clear();
          decoded.forEach((k, v) {
            if (v is Map) {
              _pendingPackages[normalizePackageId(k)] =
                  Map<String, dynamic>.from(v);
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
      _scheduleExpiry();
    } catch (e) {
      debugPrint("[SubscriptionService] Init error: $e");
    }
  }
  
  
  
  
  

  static bool _isClockTamperedSync() {
    final deviceNow = DateTime.now().toUtc();
    if (_cachedActivatedAt != null &&
        _nowUtc().add(const Duration(minutes: 2))
            .isBefore(_cachedActivatedAt!.toUtc())) {
      return true;
    }
    // Device clock moved BACKWARDS since we last saw it -> cheating.
    if (_cachedCheckpoint != null &&
        deviceNow
            .add(const Duration(minutes: 2))
            .isBefore(_cachedCheckpoint!.toUtc())) {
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
    final now = _nowUtc();
    final perPkgExp = _packageExpiries[pkgId];
    if (perPkgExp != null) {
      return !now.isAfter(perPkgExp.toUtc());
    }
    if (_cachedExpiresAt != null) {
      return !now.isAfter(_cachedExpiresAt!.toUtc());
    }
    // A package with NO expiry record is never valid (prevents forever-open).
    return false;
  }

  static bool _hasAnyActivePackageSync(Iterable<String> candidates) {
    for (final id in candidates) {
      if (isPackageActiveSync(id)) return true;
    }
    return false;
  }

  /// Time left per started package, on server-corrected time.
  static Map<String, Duration> getPackageTimeLeftSync() => {
        for (final e in _packageExpiries.entries)
          e.key: e.value.toUtc().difference(_nowUtc())
      };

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
      return _nowUtc().isAfter(_cachedExpiresAt!.toUtc());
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
    final now = _nowUtc();
    final deviceNow = DateTime.now().toUtc();
    final candidateExpires = now.add(duration);

    _cachedActivatedAt ??= now;
    _cachedCheckpoint = deviceNow;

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
    await prefs.setString(_checkpointKey, deviceNow.toIso8601String());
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
    final diff = exp.difference(_nowUtc()).inMinutes;
    return diff > 0 ? diff : 0;
  }

  /// Returns all approved packages waiting for student to tap "Start Your Package".
  static Map<String, Map<String, dynamic>> getPendingPackagesSync() {
    return Map<String, Map<String, dynamic>>.unmodifiable(_pendingPackages);
  }

  static Future<Map<String, Map<String, dynamic>>> getPendingPackages() async {
    await init();
    return getPendingPackagesSync();
  }

  static bool isPackagePendingSync(String rawPackageId) {
    final pkgId = normalizePackageId(rawPackageId);
    return pkgId.isNotEmpty && _pendingPackages.containsKey(pkgId);
  }

  static int? getPendingDurationMinutesSync(String rawPackageId) {
    final pkgId = normalizePackageId(rawPackageId);
    final entry = _pendingPackages[pkgId];
    if (entry == null) return null;
    final rawMins = entry['duration_minutes'];
    if (rawMins is num) return rawMins.toInt();
    return int.tryParse(rawMins?.toString() ?? '');
  }

  /// Exact remaining Duration for a single active package ID.
  static Duration? getRemainingDurationForPackageSync(String rawPackageId) {
    final pkgId = normalizePackageId(rawPackageId);
    if (!isPackageActiveSync(pkgId)) return Duration.zero;
    final exp = getPackageExpirySync(pkgId);
    if (exp == null) return null;
    final diff = exp.toUtc().difference(_nowUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  static int? getRemainingMinutesForPackageSync(String rawPackageId) {
    final d = getRemainingDurationForPackageSync(rawPackageId);
    return d?.inMinutes;
  }

  static String formatDurationMinutes(int totalMinutes,
      {String languageCode = 'en'}) {
    final bool isAm = languageCode == 'am';
    if (totalMinutes <= 0) return isAm ? '0 ደቂቃ' : '0 mins';
    final int days = totalMinutes ~/ (24 * 60);
    final int hours = (totalMinutes % (24 * 60)) ~/ 60;
    final int mins = totalMinutes % 60;

    if (days >= 365) {
      final int years = days ~/ 365;
      return isAm ? '$years ዓመት' : '$years year${years > 1 ? 's' : ''}';
    }
    if (days > 0) {
      if (hours > 0) {
        return isAm ? '$days ቀን $hours ሰዓት' : '${days}d ${hours}h';
      }
      return isAm ? '$days ቀን' : '$days day${days > 1 ? 's' : ''}';
    }
    if (hours > 0) {
      if (mins > 0) {
        return isAm ? '$hours ሰዓት $mins ደቂቃ' : '${hours}h ${mins}m';
      }
      return isAm ? '$hours ሰዓት' : '$hours hr${hours > 1 ? 's' : ''}';
    }
    return isAm ? '$mins ደቂቃ' : '$mins min${mins > 1 ? 's' : ''}';
  }

  static String formatPackageRemainingTimeSync(String rawPackageId,
      {String languageCode = 'en'}) {
    final bool isAm = languageCode == 'am';
    final rem = getRemainingDurationForPackageSync(rawPackageId);
    if (rem == null) return isAm ? 'ንቁ (Active)' : 'Active';
    if (rem <= Duration.zero) return isAm ? 'ጊዜው አልቋል' : 'Expired';

    final int days = rem.inDays;
    final int hours = rem.inHours % 24;
    final int mins = rem.inMinutes % 60;

    if (days > 0) {
      return isAm
          ? '$days ቀን ከ $hours ሰዓት ቀርቷል'
          : '${days}d ${hours}h left';
    }
    if (hours > 0) {
      return isAm
          ? '$hours ሰዓት ከ $mins ደቂቃ ቀርቷል'
          : '${hours}h ${mins}m left';
    }
    final int safeMins = mins > 0 ? mins : 1;
    return isAm ? '$safeMins ደቂቃ ቀርቷል' : '${safeMins}m left';
  }

  /// Starts countdown for an approved pending package via `activate_ready_package` RPC.
  static Future<PackageActivationResult> activateReadyPackage(
    String packageId, {
    String languageCode = 'en',
  }) async {
    final bool isAm = languageCode == 'am';
    await init();

    final bool isAuth = await CredentialAuthService.isAuthenticated();
    if (!isAuth) {
      return PackageActivationResult(
        success: false,
        packageId: normalizePackageId(packageId),
        message: isAm
            ? 'እባክዎ መጀመሪያ በመለያዎ ይግቡ (Login)።'
            : 'Please log in first to activate your package.',
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString('user_phoneNumber') ??
        prefs.getString('phone_number') ??
        '';
    final sessionToken = await SessionService.getSessionToken();
    final deviceId = await DeviceService.getPersistentDeviceId();

    if (phone.isEmpty || sessionToken.isEmpty) {
      return PackageActivationResult(
        success: false,
        packageId: normalizePackageId(packageId),
        message: isAm
            ? 'የመለያ መረጃ አልተገኘም። እባክዎ እንደገና ይግቡ።'
            : 'Session unavailable. Please sign in again.',
      );
    }

    final normId = normalizePackageId(packageId);
    final rawKey = (_pendingPackages[normId]?['raw_package_id']?.toString() ??
            packageId)
        .trim()
        .toLowerCase();

    // "Start Your Package" ALWAYS needs internet: the countdown starts on the
    // server clock, so it can never be started (or re-started) offline.
    final bool online = await OfflineManager.isNetworkAvailable();
    if (!online) {
      return PackageActivationResult(
        success: false,
        packageId: normId,
        message: isAm
            ? 'ፓኬጅን ለመጀመር የኢንተርኔት ግንኙነት ያስፈልጋል። እባክዎ ዳታ ወይም Wi-Fi ያብሩና እንደገና ይሞክሩ።'
            : 'Internet is required to start a package. Please turn on data or Wi-Fi and try again.',
      );
    }

    if (_isActivating) {
      return PackageActivationResult(
        success: false,
        packageId: normId,
        message: isAm ? 'እባክዎ ይጠብቁ…' : 'Please wait…',
      );
    }
    _isActivating = true;

    try {
      final res = await SupabaseFailoverService.rpc(
        'activate_ready_package',
        params: {
          'p_phone_number': sanitizeEthiopianPhone(phone),
          'p_session_token': sessionToken,
          'p_device_id': deviceId,
          'p_package_id': rawKey,
        },
      ).timeout(const Duration(seconds: 10));

      if (res is! Map) {
        return PackageActivationResult(
          success: false,
          packageId: normId,
          message: isAm
              ? 'ከሰርቨር ያልተጠበቀ መልስ መጥቷል።'
              : 'Unexpected response from server.',
        );
      }

      final map = Map<String, dynamic>.from(res);
      if (map['success'] != true) {
        // Pull the real server state (e.g. "already started") so UI is correct.
        try {
          await syncWithSupabase(phone);
        } catch (_) {}
        return PackageActivationResult(
          success: false,
          packageId: normId,
          message: map['message']?.toString() ??
              (isAm
                  ? 'ፓኬጁን ማስጀመር አልተቻለም።'
                  : 'Could not activate this package.'),
        );
      }

      _pendingPackages.remove(normId);
      await applyStudentSubscriptionRecord(map);

      final DateTime? expDt =
          DateTime.tryParse(map['expires_at']?.toString() ?? '')?.toUtc();

      return PackageActivationResult(
        success: true,
        packageId: normId,
        expiresAt: expDt,
        message: isAm
            ? 'ፓኬጅዎ በተሳካ ሁኔታ ተጀምሯል! መልካም ትምህርት።'
            : 'Package started! Enjoy your lessons.',
      );
    } catch (e) {
      debugPrint('[SubscriptionService] activateReadyPackage error: $e');
      return PackageActivationResult(
        success: false,
        packageId: normId,
        message: isAm
            ? 'ፓኬጁን ለማስጀመር የኢንተርኔት ግንኙነት ያስፈልጋል። እባክዎ እንደገና ይሞክሩ።'
            : 'Network error while activating package. Please check your connection and try again.',
      );
    } finally {
      _isActivating = false;
    }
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

    // Learn the real server time (defeats a wrong / tampered device clock).
    final DateTime? serverNow =
        DateTime.tryParse(record['server_now']?.toString() ?? '')?.toUtc();
    if (serverNow != null) {
      _serverOffset = serverNow.difference(DateTime.now().toUtc());
      await prefs.setInt(_serverOffsetKey, _serverOffset.inMilliseconds);
    }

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

// Parse pending_packages JSONB from DB (`students.pending_packages`)
    _pendingPackages.clear();
    dynamic rawPending = record['pending_packages'];
    if (rawPending is String && rawPending.trim().startsWith('{')) {
      try {
        rawPending = jsonDecode(rawPending);
      } catch (_) {}
    }
    if (rawPending is Map) {
      rawPending.forEach((k, v) {
        final rawKey = k.toString().trim();
        final normKey = normalizePackageId(rawKey);
        if (normKey.isNotEmpty) {
          final entry = v is Map
              ? Map<String, dynamic>.from(v)
              : <String, dynamic>{};
          entry['raw_package_id'] = rawKey;
          entry['package_id'] = normKey;
          _pendingPackages[normKey] = entry;
        }
      });
    }
    await prefs.setString(_pendingPackagesKey, jsonEncode(_pendingPackages));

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

    if (record.containsKey('is_admin')) {
      final bool dbAdmin = record['is_admin'] == true;
      _isAdmin = dbAdmin;
      await prefs.setBool(_isAdminKey, dbAdmin);
    }
        
    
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
    final now = _nowUtc();
    final deviceNow = DateTime.now().toUtc();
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
    await prefs.setString(_checkpointKey, deviceNow.toIso8601String());
    await prefs.setStringList(_unlockedKey, _unlockedPackages.toList());
    await _persistExpiries(prefs);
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
    return _hasAnyActivePackageSync([
      packageId,
      'pkg_all_grades',
      'all_grades',
      'all_inclusive',
      'pkg_all_inclusive',
    ]);
  }

  static Future<bool> isGradeUnlocked(int grade, {String? subject}) async {
    await init();
    return isGradeUnlockedSync(grade, subject: subject);
  }
//end 





  static Future<bool> isUnitAccessible(int grade, int unitNumber,
      {String? subject}) async {
    if (unitNumber <= 1) return true;
    await init();
    return isUnitAccessibleSync(grade, unitNumber, subject: subject);
  }

  static Future<Set<String>> getUnlockedPackages() async {
    await init();
    return Set.unmodifiable(
        _unlockedPackages.where((p) => isPackageActiveSync(p)).toSet());
  }

  static Set<String> getUnlockedPackagesSync() {
    return Set.unmodifiable(
        _unlockedPackages.where((p) => isPackageActiveSync(p)).toSet());
  }

  /// Checks Full Grade, All-Grades VIP, or Full Subject access (respecting per-package expiry).
  static bool isGradeUnlockedSync(int grade, {String? subject}) {
    if (_hasAnyActivePackageSync([
      'pkg_all_grades',
      'all_grades',
      'all_inclusive',
      'pkg_all_inclusive',
      'pkg_all_inclusive_g$grade',
      'all',
      'pkg_grade_$grade',
      'grade_$grade',
      'pkg_g$grade',
    ])) {
      return true;
    }

    if (subject != null && subject.trim().isNotEmpty) {
      final String slug = normalizeSubjectSlug(subject);
      return _hasAnyActivePackageSync([
        'pkg_g${grade}_$slug',
        'pkg_grade_${grade}_$slug',
        'pkg_${grade}_$slug',
        'g${grade}_$slug',
        slug,
      ]);
    }

    return false;
  }

  /// Grade 12 Entrance Exam (Exam Mode) access — separated by Natural / Social stream
  static bool hasExamMode12AccessSync({String? stream}) {
    if (_hasAnyActivePackageSync([
      'pkg_exam_12',
      'pkg_grade_12',
      'pkg_all_grades',
    ])) {
      return true;
    }
    if (stream != null && stream.trim().isNotEmpty) {
      final s = stream.trim().toLowerCase();
      if (s == 'social' && isPackageActiveSync('pkg_exam_12_social')) {
        return true;
      }
      if (s == 'natural' && isPackageActiveSync('pkg_exam_12_natural')) {
        return true;
      }
    }
    return isGradeUnlockedSync(12);
  }

  static bool hasAnyExamMode12AccessSync() {
    return hasExamMode12AccessSync(stream: 'Natural') ||
        hasExamMode12AccessSync(stream: 'Social');
  }

  static bool isAdminSync() => _isAdmin;

  static Future<bool> isAdmin() async {
    await init();
    return _isAdmin;
  }

  static bool hasFullAccessSync({int? grade}) {
    if (_hasAnyActivePackageSync([
      'pkg_all_grades',
      'all_grades',
      'all_inclusive',
      'pkg_all_inclusive',
    ])) {
      return true;
    }
    if (grade != null) {
      return _hasAnyActivePackageSync([
        'pkg_grade_$grade',
        'grade_$grade',
        'pkg_all_inclusive_g$grade',
      ]);
    }
    return false;
  }

  static bool hasVideoAccessSync(
      {int? grade, String? subject, int? unitNumber}) {
    if (hasFullAccessSync(grade: grade)) return true;

    if (_hasAnyActivePackageSync([
      'video_all',
      'pkg_video_all',
      'pkg_all_videos',
    ])) {
      return true;
    }

    if (grade != null &&
        _hasAnyActivePackageSync([
          'pkg_video_grade_$grade',
          'video_grade_$grade',
          'pkg_video_g$grade',
        ])) {
      return true;
    }

    if (grade != null && subject != null && subject.trim().isNotEmpty) {
      final slug = normalizeSubjectSlug(subject);
      if (_hasAnyActivePackageSync([
        'pkg_g${grade}_${slug}_video',
        '${slug}_video',
      ])) {
        return true;
      }
      if (unitNumber != null &&
          _hasAnyActivePackageSync(
              _unitPackageIds(grade, subject, unitNumber, 'video'))) {
        return true;
      }
    }

    return isGradeUnlockedSync(grade ?? 0, subject: subject);
  }

  /// Notes / Short Note PDF access ONLY (strictly separated from `_quiz` packages)
  static bool hasPdfAccessSync(
      {int? grade, String? subject, int? unitNumber}) {
    if (hasFullAccessSync(grade: grade)) return true;

    if (_hasAnyActivePackageSync([
      'pkg_note_all',
      'pkg_notes_all',
      'notes_all',
      'pkg_pdf_all',
      'pdf_all',
    ])) {
      return true;
    }

    if (grade != null &&
        _hasAnyActivePackageSync([
          'pkg_grade_${grade}_note',
          'pkg_pdf_grade_$grade',
          'pdf_grade_$grade',
          'notes_grade_$grade',
          'pkg_notes_g$grade',
        ])) {
      return true;
    }

    if (grade != null && subject != null && subject.trim().isNotEmpty) {
      final slug = normalizeSubjectSlug(subject);
      if (_hasAnyActivePackageSync([
        'pkg_g${grade}_${slug}_note',
        'pkg_g${grade}_${slug}_pdf',
        '${slug}_note',
        '${slug}_pdf',
        '${slug}_notes',
      ])) {
        return true;
      }
      if (unitNumber != null &&
          _hasAnyActivePackageSync(
              _unitPackageIds(grade, subject, unitNumber, 'note'))) {
        return true;
      }
    }

    return isGradeUnlockedSync(grade ?? 0, subject: subject);
  }

  /// Practice & Unit Quiz access ONLY (strictly separated from `_note` packages)
  static bool hasQuizAccessSync(
      {int? grade, String? subject, int? unitNumber}) {
    if (hasFullAccessSync(grade: grade)) return true;

    if (_hasAnyActivePackageSync([
      'pkg_quiz_all',
      'quiz_all',
      'questions_all',
      'pkg_questions_all',
    ])) {
      return true;
    }

    if (grade != null &&
        _hasAnyActivePackageSync([
          'pkg_grade_${grade}_quiz',
          'pkg_quiz_grade_$grade',
          'quiz_grade_$grade',
          'questions_grade_$grade',
          'pkg_quiz_g$grade',
        ])) {
      return true;
    }

    if (grade != null && subject != null && subject.trim().isNotEmpty) {
      final slug = normalizeSubjectSlug(subject);
      if (_hasAnyActivePackageSync([
        'pkg_g${grade}_${slug}_quiz',
        '${slug}_quiz',
      ])) {
        return true;
      }
      if (unitNumber != null &&
          _hasAnyActivePackageSync(
              _unitPackageIds(grade, subject, unitNumber, 'quiz'))) {
        return true;
      }
    }

    return isGradeUnlockedSync(grade ?? 0, subject: subject);
  }

  static bool isVideoUnitAccessibleSync(int grade, int unitNumber,
  
  

  
      {String? subject}) {
    if (unitNumber <= 1) return true;
    return hasVideoAccessSync(
        grade: grade, subject: subject, unitNumber: unitNumber);
  }

  static bool isPdfUnitAccessibleSync(int grade, int unitNumber,
      {String? subject}) {
    if (unitNumber <= 1) return true;
    return hasPdfAccessSync(
        grade: grade, subject: subject, unitNumber: unitNumber);
  }

  static bool isQuizUnitAccessibleSync(int grade, int unitNumber,
      {String? subject}) {
    if (unitNumber <= 1) return true;
    return hasQuizAccessSync(
        grade: grade, subject: subject, unitNumber: unitNumber);
  }

  static Future<bool> isVideoUnitAccessible(int grade, int unitNumber,
      {String? subject}) async {
    if (unitNumber <= 1) return true;
    await init();
    return hasVideoAccessSync(
        grade: grade, subject: subject, unitNumber: unitNumber);
  }

  static Future<bool> isPdfUnitAccessible(int grade, int unitNumber,
      {String? subject}) async {
    if (unitNumber <= 1) return true;
    await init();
    return isPdfUnitAccessibleSync(grade, unitNumber, subject: subject);
  }

  static Future<bool> isQuizUnitAccessible(int grade, int unitNumber,
      {String? subject}) async {
    if (unitNumber <= 1) return true;
    await init();
    return isQuizUnitAccessibleSync(grade, unitNumber, subject: subject);
  }

  static bool isUnitAccessibleSync(int grade, int unitNumber,
      {String? subject}) {
    if (unitNumber <= 1) return true;
    return isGradeUnlockedSync(grade, subject: subject) ||
        hasPdfAccessSync(
            grade: grade, subject: subject, unitNumber: unitNumber) ||
        hasQuizAccessSync(
            grade: grade, subject: subject, unitNumber: unitNumber);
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

class PackageActivationResult {
  final bool success;
  final String packageId;
  final String message;
  final DateTime? expiresAt;

  const PackageActivationResult({
    required this.success,
    required this.packageId,
    required this.message,
    this.expiresAt,
  });
}