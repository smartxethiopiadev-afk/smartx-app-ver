import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'offline_manager.dart';

class AppConfig {
  static const String supabaseUrl = 'https://hvohweprzfkhqrcrtepw.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imh2b2h3ZXByemZraHFyY3J0ZXB3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODI5NDIwOTIsImV4cCI6MjA5ODUxODA5Mn0.LtJJ7kS_6W-Jri8EBnrbWihmRPjvSe8b3uYpjxUdhi4';
}

class ShortNoteModel {
  final int grade;
  final String subject;
  final int unitNumber;
  final String pdfUrl;

  const ShortNoteModel({
    required this.grade,
    required this.subject,
    required this.unitNumber,
    required this.pdfUrl,
  });

  factory ShortNoteModel.fromJson(Map<String, dynamic> json) {
    int parseValToInt(dynamic val, int fallback) {
      if (val == null) return fallback;
      if (val is int) return val;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString().trim()) ?? fallback;
    }

    return ShortNoteModel(
      grade: parseValToInt(json['grade'], 0),
      subject: (json['subject'] ?? '').toString().trim(),
      unitNumber: parseValToInt(json['unit_number'] ?? json['unit'], 1),
      pdfUrl: (json['pdf_url'] ?? json['file_url'] ?? json['url'] ?? '')
          .toString()
          .trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'grade': grade,
        'subject': subject,
        'unit_number': unitNumber,
        'pdf_url': pdfUrl,
      };
}

class ShortNoteService {
  static final SupabaseClient _supabase = Supabase.instance.client;
  static final Map<String, String> _pdfUrlCache = {};
  static final Map<String, List<ShortNoteModel>> _notesCache = {};

  static String _normalizeSubject(String raw) {
    final s = raw.toLowerCase().trim();
    if (s.contains('econ')) return 'economics';
    if (s.contains('math')) return 'mathematics';
    if (s.contains('phys')) return 'physics';
    if (s.contains('chem')) return 'chemistry';
    if (s.contains('bio')) return 'biology';
    if (s.contains('civ')) return 'civics';
    if (s.contains('eng')) return 'english';
    if (s.contains('geog') || s.contains('geo')) return 'geography';
    if (s.contains('hist')) return 'history';
    if (s.contains('agri') || s.contains('agr')) return 'agriculture';
    if (s.contains('ict') || s.contains('info')) return 'ict';
    return s;
  }

  static String _getCacheKey(int grade, String subject, int unitNumber) {
    final cleanSubject = subject.toLowerCase().trim();
    return 'g${grade}_${cleanSubject}_u$unitNumber';
  }

  static Future<void> preFetchSubjectNotes({
    required int grade,
    required String subject,
  }) async {
    try {
      final notes = await fetchShortNotes(grade: grade, subject: subject);
      for (final note in notes) {
        if (note.pdfUrl.isNotEmpty) {
          _pdfUrlCache[_getCacheKey(note.grade, note.subject, note.unitNumber)] =
              note.pdfUrl;
        }
      }
    } catch (_) {}
  }

  static Future<String?> getPdfUrl({
    required int grade,
    required String subject,
    required int unitNumber,
  }) async {
    final cacheKey = _getCacheKey(grade, subject, unitNumber);
    if (_pdfUrlCache.containsKey(cacheKey) &&
        _pdfUrlCache[cacheKey]!.isNotEmpty) {
      return _pdfUrlCache[cacheKey];
    }

    try {
      final cleanSubject = subject.trim();
      final normalized = _normalizeSubject(cleanSubject);

      var response = await _supabase
          .from('short_notes')
          .select('pdf_url')
          .eq('grade', grade)
          .ilike('subject', cleanSubject)
          .eq('unit_number', unitNumber)
          .limit(1)
          .timeout(const Duration(seconds: 5));

      if (response.isEmpty && normalized != cleanSubject.toLowerCase()) {
        response = await _supabase
            .from('short_notes')
            .select('pdf_url')
            .eq('grade', grade)
            .ilike('subject', normalized)
            .eq('unit_number', unitNumber)
            .limit(1)
            .timeout(const Duration(seconds: 5));
      }

      if (response.isEmpty) {
        response = await _supabase
            .from('short_notes')
            .select('pdf_url')
            .eq('grade', grade)
            .ilike('subject', '%$cleanSubject%')
            .eq('unit_number', unitNumber)
            .limit(1)
            .timeout(const Duration(seconds: 5));
      }

      if (response.isNotEmpty) {
        final rawUrl = (response.first['pdf_url'] ?? '').toString().trim();
        if (rawUrl.isNotEmpty) {
          _pdfUrlCache[cacheKey] = rawUrl;
          return rawUrl;
        }
      }
    } catch (e) {
      debugPrint('[ShortNoteService] Fast query note for pdf_url: $e');
    }
    return null;
  }

  static Future<List<ShortNoteModel>> fetchShortNotes({
    required int grade,
    required String subject,
    int? unitNumber,
  }) async {
    final cacheKey = unitNumber != null
        ? _getCacheKey(grade, subject, unitNumber)
        : 'g${grade}_${subject.toLowerCase().trim()}_all';

    if (_notesCache.containsKey(cacheKey) &&
        _notesCache[cacheKey]!.isNotEmpty) {
      return _notesCache[cacheKey]!;
    }

    try {
      final cleanSubject = subject.trim();
      var query = _supabase
          .from('short_notes')
          .select('grade, subject, unit_number, pdf_url')
          .eq('grade', grade)
          .ilike('subject', cleanSubject);

      if (unitNumber != null && unitNumber > 0) {
        query = query.eq('unit_number', unitNumber);
      }

      final List<dynamic> res = await query
          .order('unit_number', ascending: true)
          .timeout(const Duration(seconds: 5));

      final notes = res
          .map((json) => ShortNoteModel.fromJson(json as Map<String, dynamic>))
          .toList();

      if (notes.isNotEmpty) {
        _notesCache[cacheKey] = notes;
        for (final n in notes) {
          if (n.pdfUrl.isNotEmpty) {
            _pdfUrlCache[_getCacheKey(n.grade, n.subject, n.unitNumber)] =
                n.pdfUrl;
          }
        }
      }

      return notes;
    } catch (e) {
      debugPrint('[ShortNoteService] Error in fetchShortNotes: $e');
      return [];
    }
  }
}

class PricePlanResult {
  final String htmlContent;
  final String? title;
  final int? grade;
  final String telegramUrl;
  final String bankInfo;
  final bool isFromCache;

  const PricePlanResult({
    required this.htmlContent,
    this.title,
    this.grade,
    this.telegramUrl = '',
    this.bankInfo = '',
    this.isFromCache = false,
  });
}

class BankAccountConfig {
  final String rawBankInfo;
  final String telebirrAccount;
  final String cbeAccount;
  final String accountHolder;
  final String telegramUrl;

  const BankAccountConfig({
    this.rawBankInfo = '',
    this.telebirrAccount = '',
    this.cbeAccount = '',
    this.accountHolder = '',
    this.telegramUrl = '',
  });

  bool get hasBankDetails =>
      rawBankInfo.trim().isNotEmpty ||
      telebirrAccount.trim().isNotEmpty ||
      cbeAccount.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'raw_bank_info': rawBankInfo,
        'telebirr_account': telebirrAccount,
        'cbe_account': cbeAccount,
        'account_holder': accountHolder,
        'telegram_url': telegramUrl,
      };

  factory BankAccountConfig.fromJson(Map<String, dynamic> json) => BankAccountConfig(
        rawBankInfo: json['raw_bank_info']?.toString() ?? '',
        telebirrAccount: json['telebirr_account']?.toString() ?? '',
        cbeAccount: json['cbe_account']?.toString() ?? '',
        accountHolder: json['account_holder']?.toString() ?? '',
        telegramUrl: json['telegram_url']?.toString() ?? '',
      );

  static BankAccountConfig parseFromRaw({
    required String bankInfo,
    String telegramUrl = '',
  }) {
    final trimmed = bankInfo.trim();
    if (trimmed.isEmpty) {
      return BankAccountConfig(telegramUrl: telegramUrl.trim());
    }

    String telebirr = '';
    String cbe = '';
    String holder = '';

    final teleMatch = RegExp(
      r'telebirr[^:\n]*[:\-]?\s*([+0-9][0-9\s\-]{7,})',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (teleMatch != null) {
      telebirr = (teleMatch.group(1) ?? '').trim();
    }

    final cbeMatch = RegExp(
      r'cbe[^:\n]*[:\-]?\s*([0-9][0-9\s\-]{8,})',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (cbeMatch != null) {
      cbe = (cbeMatch.group(1) ?? '').trim();
    }

    final holderMatch = RegExp(r'\(([^)]+)\)').firstMatch(trimmed);
    if (holderMatch != null) {
      holder = (holderMatch.group(1) ?? '').trim();
    }

    return BankAccountConfig(
      rawBankInfo: trimmed,
      telebirrAccount: telebirr,
      cbeAccount: cbe,
      accountHolder: holder,
      telegramUrl: telegramUrl.trim(),
    );
  }
}

class SupportContactConfig {
  final String name;
  final String phone;
  final String telegramHandle;
  final String telegramUrl;
  final String email;

  const SupportContactConfig({
    this.name = '',
    this.phone = '',
    this.telegramHandle = '',
    this.telegramUrl = '',
    this.email = '',
  });

  bool get hasAnyContact =>
      phone.trim().isNotEmpty ||
      telegramUrl.trim().isNotEmpty ||
      telegramHandle.trim().isNotEmpty ||
      email.trim().isNotEmpty;
}

class PricePlanService {
  static final SupabaseClient _supabase = Supabase.instance.client;
  static const String _cacheKeyPrefix = 'cached_price_plan_html_';
  static const String _cachedBankKey = 'cached_bank_account_info_v2';
  static const String _cachedTelegramKey = 'cached_support_telegram_v2';

  /// Fetches pricing plan HTML, bank details, and support URL strictly from `videos`
  /// (`video_type IN ('price_plan', 'app_config')`). Returns cached HTML offline, or `null` if DB is empty.
  static Future<PricePlanResult?> fetchPricePlan({
    int? grade,
    String? subject,
  }) async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();

    if (!hasConn) {
      final cached = await getCachedPricePlan(grade: grade);
      if (cached != null && cached.trim().isNotEmpty) {
        final cachedTelegram = await _getCachedTelegramUrl();
        return PricePlanResult(
          htmlContent: cached,
          telegramUrl: cachedTelegram,
          isFromCache: true,
        );
      }
      return null;
    }

    try {
      final resp = await _supabase
          .from('videos')
          .select('*')
          .inFilter('video_type', ['price_plan', 'app_config'])
          .eq('is_active', true)
          .order('updated_at', ascending: false)
          .limit(20)
          .timeout(const Duration(seconds: 6));

      if (resp.isNotEmpty) {
        final rows = resp.map((r) => Map<String, dynamic>.from(r)).toList();
        Map<String, dynamic>? matched;

        if (grade != null) {
          for (final r in rows) {
            final int? tGrade = (r['target_grade'] as num?)?.toInt();
            final int? g = (r['grade'] as num?)?.toInt();
            final String pHtml = (r['html_content'] ?? r['price_plan_html'] ?? '').toString().trim();
            if (pHtml.isEmpty) continue;
            if (tGrade == grade || g == grade) {
              matched = r;
              break;
            }
          }
        }

        matched ??= rows.firstWhere(
          (r) {
            final String pHtml = (r['html_content'] ?? r['price_plan_html'] ?? '').toString().trim();
            final int? tGrade = (r['target_grade'] as num?)?.toInt();
            final int? g = (r['grade'] as num?)?.toInt();
            return pHtml.isNotEmpty && ((g == null || g == 0) && tGrade == null);
          },
          orElse: () => rows.firstWhere(
            (r) => (r['html_content'] ?? r['price_plan_html'] ?? '').toString().trim().isNotEmpty,
            orElse: () => rows.first,
          ),
        );

        final String htmlCol = matched['html_content']?.toString().trim() ?? '';
        final String pricePlanCol = matched['price_plan_html']?.toString().trim() ?? '';
        final String html = htmlCol.isNotEmpty ? htmlCol : pricePlanCol;
        final String bankInfo = matched['bank_account_info']?.toString().trim() ?? '';
        final String tgUrl = (matched['telegram_admin_url']?.toString().trim().isNotEmpty ?? false)
            ? matched['telegram_admin_url'].toString().trim()
            : (matched['link_url']?.toString().trim() ?? '');

        if (bankInfo.isNotEmpty || tgUrl.isNotEmpty) {
          await _cacheBankConfig(
            BankAccountConfig.parseFromRaw(bankInfo: bankInfo, telegramUrl: tgUrl),
          );
        }

        if (html.isNotEmpty) {
          await _cachePricePlan(html, grade: grade);
          return PricePlanResult(
            htmlContent: html,
            title: matched['title']?.toString(),
            grade: (matched['target_grade'] as num?)?.toInt() ??
                ((matched['grade'] as num?)?.toInt() == 0 ? grade : (matched['grade'] as num?)?.toInt()) ??
                grade,
            telegramUrl: tgUrl,
            bankInfo: bankInfo,
            isFromCache: false,
          );
        }
      }
    } catch (e) {
      debugPrint('[PricePlanService] query videos(price_plan) notice: $e');
    }

    final cached = await getCachedPricePlan(grade: grade);
    if (cached != null && cached.trim().isNotEmpty) {
      final cachedTelegram = await _getCachedTelegramUrl();
      return PricePlanResult(
        htmlContent: cached,
        telegramUrl: cachedTelegram,
        isFromCache: true,
      );
    }

    return null;
  }

  /// Fetches bank account details strictly from `videos` (`video_type IN ('price_plan', 'app_config')`).
  static Future<BankAccountConfig> fetchBankAccountInfo() async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (hasConn) {
      try {
        final resp = await _supabase
            .from('videos')
            .select('bank_account_info, telegram_admin_url, link_url, title, description')
            .inFilter('video_type', ['price_plan', 'app_config'])
            .eq('is_active', true)
            .order('updated_at', ascending: false)
            .limit(10)
            .timeout(const Duration(seconds: 5));

        for (final row in resp) {
          final bankInfo = row['bank_account_info']?.toString().trim() ?? '';
          final tgUrl = (row['telegram_admin_url']?.toString().trim().isNotEmpty ?? false)
              ? row['telegram_admin_url'].toString().trim()
              : (row['link_url']?.toString().trim() ?? '');
          if (bankInfo.isNotEmpty || tgUrl.isNotEmpty) {
            final config = BankAccountConfig.parseFromRaw(
              bankInfo: bankInfo,
              telegramUrl: tgUrl,
            );
            await _cacheBankConfig(config);
            return config;
          }
        }
      } catch (e) {
        debugPrint('[PricePlanService] fetchBankAccountInfo notice: $e');
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachedBankKey);
      if (raw != null && raw.isNotEmpty) {
        return BankAccountConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (_) {}

    return const BankAccountConfig();
  }

  static Future<void> _cacheBankConfig(BankAccountConfig config) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachedBankKey, jsonEncode(config.toJson()));
      if (config.telegramUrl.isNotEmpty) {
        await prefs.setString(_cachedTelegramKey, config.telegramUrl);
      }
    } catch (_) {}
  }

  static Future<String> _getCachedTelegramUrl() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_cachedTelegramKey) ?? '';
    } catch (_) {
      return '';
    }
  }

  static Future<void> _cachePricePlan(String html, {int? grade}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_cacheKeyPrefix${grade ?? 'all'}', html);
    } catch (_) {}
  }

  static Future<String?> getCachedPricePlan({int? grade}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('$_cacheKeyPrefix${grade ?? 'all'}') ??
          prefs.getString('${_cacheKeyPrefix}all');
    } catch (_) {
      return null;
    }
  }
}

/// Centralized Dynamic Support Contact & Launcher Service (DB-backed, zero hardcoded PII).
class ContactService {
  static Future<SupportContactConfig> fetchSupportContact() async {
    try {
      final bool hasConn = await OfflineManager.isNetworkAvailable();
      if (hasConn) {
        final resp = await Supabase.instance.client
            .from('videos')
            .select('title, description, bank_account_info, telegram_admin_url, link_url, link_label')
            .inFilter('video_type', ['app_config', 'price_plan'])
            .eq('is_active', true)
            .order('updated_at', ascending: false)
            .limit(5)
            .timeout(const Duration(seconds: 5));

        for (final row in resp) {
          final tgUrl = (row['telegram_admin_url']?.toString().trim().isNotEmpty ?? false)
              ? row['telegram_admin_url'].toString().trim()
              : (row['link_url']?.toString().trim() ?? '');
          final desc = row['description']?.toString() ?? '';
          final bank = row['bank_account_info']?.toString() ?? '';
          final combined = '$desc\n$bank';

          String phone = '';
          final phoneMatch = RegExp(r'(\+?251[79]\d{8}|0[79]\d{8})').firstMatch(combined);
          if (phoneMatch != null) {
            phone = phoneMatch.group(0) ?? '';
          }

          String email = '';
          final emailMatch = RegExp(r'[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}').firstMatch(combined);
          if (emailMatch != null) {
            email = emailMatch.group(0) ?? '';
          }

          String handle = '';
          if (tgUrl.contains('t.me/')) {
            final seg = tgUrl.split('t.me/').last.split('/').first.split('?').first.trim();
            if (seg.isNotEmpty) handle = '@$seg';
          }

          if (tgUrl.isNotEmpty || phone.isNotEmpty || email.isNotEmpty) {
            return SupportContactConfig(
              name: row['link_label']?.toString().trim() ?? '',
              phone: phone,
              telegramHandle: handle,
              telegramUrl: tgUrl,
              email: email,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[ContactService] fetchSupportContact notice: $e');
    }
    return const SupportContactConfig();
  }

  static Future<void> openTelegram(
    BuildContext context, {
    String? customUrl,
    bool isAmharic = true,
  }) async {
    String url = (customUrl ?? '').trim();
    if (url.isEmpty) {
      final cfg = await fetchSupportContact();
      url = cfg.telegramUrl.trim();
    }

    if (url.isNotEmpty) {
      final Uri? uri = Uri.tryParse(url);
      if (uri != null) {
        try {
          if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            return;
          }
        } catch (_) {}
      }
      await Clipboard.setData(ClipboardData(text: url));
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          url.isNotEmpty
              ? (isAmharic ? 'አገናኙ ተቀድቷል፡ $url' : 'Support link copied: $url')
              : (isAmharic
                  ? 'እባክዎን የውስጥ አስተያየት እና ሪፖርት (Feedback & Reports) ገጽን ይጠቀሙ።'
                  : 'Please use the in-app Feedback & Reports page to reach support.'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: const Color(0xFF0284C7),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  static Future<void> callSupport(
    BuildContext context, {
    required String phone,
    bool isAmharic = true,
  }) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleanPhone.isEmpty) return;
    final Uri uri = Uri(scheme: 'tel', path: cleanPhone);
    bool launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}

    if (!launched) {
      await Clipboard.setData(ClipboardData(text: phone));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAmharic ? 'የስልክ ቁጥሩ ተቀድቷል፡ $phone' : 'Phone number copied: $phone',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  static Future<void> emailSupport(
    BuildContext context, {
    required String email,
    String subject = 'Student Support Inquiry',
    bool isAmharic = true,
  }) async {
    if (email.trim().isEmpty) return;
    final Uri uri = Uri(
      scheme: 'mailto',
      path: email.trim(),
      queryParameters: {'subject': subject},
    );
    bool launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}

    if (!launched) {
      await Clipboard.setData(ClipboardData(text: email.trim()));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAmharic ? 'ኢሜይሉ ተቀድቷል፡ $email' : 'Email copied: $email',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          backgroundColor: const Color(0xFF0284C7),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
