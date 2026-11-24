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

class PricePlanService {
  static final SupabaseClient _supabase = Supabase.instance.client;
  static const String _cacheKeyPrefix = 'cached_price_plan_html_';

  static Future<PricePlanResult?> fetchPricePlan({
    int? grade,
    String? subject,
  }) async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();

    if (!hasConn) {
      final cached = await getCachedPricePlan(grade: grade);
      if (cached != null) {
        return PricePlanResult(
          htmlContent: cached,
          isFromCache: true,
        );
      }
      return null;
    }

    try {
      final resp = await _supabase
          .from('app_tutorials')
          .select('*')
          .not('price_plan_html', 'is', null)
          .limit(1)
          .maybeSingle();

      if (resp != null) {
        final String html = resp['price_plan_html']?.toString() ?? '';
        if (html.trim().isNotEmpty) {
          await _cachePricePlan(html, grade: grade);
          return PricePlanResult(
            htmlContent: html,
            title: resp['title']?.toString(),
            grade: grade,
            telegramUrl: resp['telegram_admin_url']?.toString() ?? '',
            bankInfo: resp['bank_account_info']?.toString() ?? '',
            isFromCache: false,
          );
        }
      }
    } catch (e) {
      debugPrint('[PricePlanService] query app_tutorials table notice: $e');
    }

    try {
      final resp = await _supabase
          .from('app_tutorials')
          .select('*')
          .limit(1)
          .maybeSingle();

      if (resp != null) {
        final String html = resp['price_plan_html']?.toString() ?? '';
        if (html.trim().isNotEmpty) {
          await _cachePricePlan(html, grade: grade);
          return PricePlanResult(
            htmlContent: html,
            title: resp['title']?.toString(),
            grade: grade,
            telegramUrl: resp['telegram_admin_url']?.toString() ?? '',
            bankInfo: resp['bank_account_info']?.toString() ?? '',
            isFromCache: false,
          );
        }
      }
    } catch (e) {
      debugPrint('[PricePlanService] query app_tutorials fallback notice: $e');
    }

    try {
      final resp = await _supabase
          .from('price_plans')
          .select('*')
          .eq('is_active', true)
          .order('grade', ascending: false, nullsFirst: false)
          .limit(10);

      if (resp.isNotEmpty) {
        Map<String, dynamic>? matched;
        if (grade != null) {
          for (final r in resp) {
            if ((r['grade'] as num?)?.toInt() == grade) {
              matched = Map<String, dynamic>.from(r);
              break;
            }
          }
        }
        matched ??= Map<String, dynamic>.from(resp.first);
        final String html = (matched['price_plan_html']?.toString().trim().isNotEmpty == true
                ? matched['price_plan_html']?.toString()
                : matched['html_content']?.toString()) ??
            '';
        if (html.trim().isNotEmpty) {
          await _cachePricePlan(html, grade: grade);
          return PricePlanResult(
            htmlContent: html,
            title: matched['title']?.toString(),
            grade: (matched['grade'] as num?)?.toInt() ?? grade,
            telegramUrl: matched['telegram_url']?.toString() ?? '',
            bankInfo: matched['bank_info']?.toString() ?? '',
            isFromCache: false,
          );
        }
      }
    } catch (e) {
      debugPrint('[PricePlanService] query price_plans fallback notice: $e');
    }

    final cached = await getCachedPricePlan(grade: grade);
    if (cached != null) {
      return PricePlanResult(htmlContent: cached, isFromCache: true);
    }

    return PricePlanResult(
      htmlContent: getDefaultWhitePricingHtml(grade: grade),
      isFromCache: false,
    );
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

  static String getDefaultWhitePricingHtml({int? grade}) {
    final gradeLabel = grade != null ? 'Grade $grade' : 'Grade 9 - 12';
    return '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    html, body {
      width: 100%;
      min-height: 100vh;
      background: linear-gradient(180deg, #f8fafc 0%, #eef6ff 100%);
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
      color: #0f172a;
    }
    .page {
      width: 100%;
      min-height: 100vh;
      padding: 20px 16px 32px;
    }
    .hero {
      text-align: center;
      margin-bottom: 18px;
      padding: 18px 14px;
      background: linear-gradient(135deg, #0284c7, #0ea5e9);
      border-radius: 20px;
      color: #ffffff;
      box-shadow: 0 10px 24px rgba(2, 132, 199, 0.22);
    }
    .badge {
      display: inline-block;
      background: rgba(255, 255, 255, 0.2);
      color: #ffffff;
      font-size: 11px;
      font-weight: 800;
      padding: 4px 12px;
      border-radius: 999px;
      letter-spacing: 0.4px;
    }
    .hero h2 {
      font-size: 21px;
      font-weight: 900;
      margin: 10px 0 6px;
    }
    .hero p {
      font-size: 12.5px;
      opacity: 0.94;
      line-height: 1.45;
    }
    .card {
      width: 100%;
      background: #ffffff;
      border: 1.5px solid #e2e8f0;
      border-radius: 18px;
      padding: 16px;
      margin-bottom: 14px;
      box-shadow: 0 4px 14px rgba(15, 23, 42, 0.04);
    }
    .card.featured {
      background: linear-gradient(180deg, #ffffff 0%, #f0fdf4 100%);
      border: 2px solid #10b981;
      box-shadow: 0 8px 20px rgba(16, 185, 129, 0.14);
    }
    .row {
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 10px;
      margin-bottom: 8px;
    }
    .title { font-size: 15.5px; font-weight: 900; color: #0284c7; }
    .featured .title { color: #047857; }
    .price { font-size: 18px; font-weight: 900; color: #0f172a; white-space: nowrap; }
    .featured .price { color: #065f46; }
    .popular-tag {
      display: inline-block;
      background: #10b981;
      color: #ffffff;
      font-size: 9.5px;
      font-weight: 900;
      padding: 3px 8px;
      border-radius: 6px;
      margin-bottom: 5px;
    }
    .desc { font-size: 12.5px; color: #475569; margin-bottom: 10px; line-height: 1.45; }
    .features {
      background: #f8fafc;
      border-radius: 10px;
      padding: 9px 11px;
      font-size: 11.5px;
      color: #334155;
      font-weight: 600;
      line-height: 1.55;
    }
    .featured .features { background: #ffffff; color: #065f46; }
    .bank-box {
      width: 100%;
      background: #ffffff;
      border: 1.5px solid #cbd5e1;
      border-radius: 18px;
      padding: 15px 16px;
    }
    .bank-title { font-size: 13px; font-weight: 900; color: #0f172a; margin-bottom: 8px; }
    .bank-item { font-size: 12.5px; color: #334155; line-height: 1.7; }
    .note { margin-top: 8px; font-size: 11px; color: #64748b; line-height: 1.4; }
  </style>
</head>
<body>
  <div class="page">
    <div class="hero">
      <span class="badge">ETHIO CONCEPT CENTER PREMIUM</span>
      <h2>$gradeLabel Learning Packages</h2>
      <p>ክፍል 1 ነፃ ነው! ሁሉንም ትምህርቶችና ፈተናዎች ለመክፈት ተመራጭ ፓኬጅ ይምረጡ</p>
    </div>

    <div class="card">
      <div class="row">
        <div class="title">1 Subject Full Course</div>
        <div class="price">250 ETB</div>
      </div>
      <p class="desc">ሁሉንም ቪዲዮዎች፣ ማጠቃለያ ማስታወሻዎች እና ልምምድ ፈተናዎች</p>
      <div class="features">✓ Full Video Lessons &nbsp;•&nbsp; ✓ Short Notes &nbsp;•&nbsp; ✓ Offline Ready</div>
    </div>

    <div class="card featured">
      <span class="popular-tag">ተመራጭ (POPULAR)</span>
      <div class="row">
        <div class="title">$gradeLabel All Subjects Pack</div>
        <div class="price">700 ETB</div>
      </div>
      <p class="desc">የክፍሉን ሁሉንም የትምህርት አይነቶች በሙሉ ያካተተ የተሟላ ጥቅል</p>
      <div class="features">✓ All Subjects & Units &nbsp;•&nbsp; ✓ Entrance Exam Mode &nbsp;•&nbsp; ✓ Offline Downloads</div>
    </div>

    <div class="bank-box">
      <div class="bank-title">💳 የክፍያ አማራጮች (Payment Options)</div>
      <div class="bank-item">
        • <b>Telebirr:</b> 09xxxxxxxx (Ethio Concept Center)<br/>
        • <b>CBE (ንግድ ባንክ):</b> 1000xxxxxxxxx (Ethio Concept Center)
      </div>
      <div class="note">* ክፍያ ከፈጸሙ በኋላ በAccount ገጽ ላይ በPayment Receipt (+) ደረሰኝዎን ይላኩ።</div>
    </div>
  </div>
</body>
</html>
''';
  }
}

/// Centralized Contact & Native App Launcher Service.
class ContactService {
  static const String developerName = 'Habtamu Yifiru';
  static const String developerPhone = '0992480372';
  static const String developerEmail = 'habtamu.yifiru.official@gmail.com';
  static const String developerTelegram = '@HabIT_Dev';
  static const String developerTelegramUrl = 'https://t.me/HabIT_Dev';

  static Future<void> callDeveloper(
    BuildContext context, {
    bool isAmharic = true,
  }) async {
    final cleanPhone = developerPhone.replaceAll(RegExp(r'[^\d+]'), '');
    final Uri uri = Uri(scheme: 'tel', path: cleanPhone);

    bool launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!launched) {
        launched = await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('[ContactService] Dial intent error: $e');
      try {
        launched = await launchUrl(uri);
      } catch (_) {
        launched = false;
      }
    }

    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: developerPhone));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAmharic
                ? 'የስልክ ቁጥሩ ተቀድቷል፡ $developerPhone'
                : 'Phone number copied: $developerPhone',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  static Future<void> emailDeveloper(
    BuildContext context, {
    String subject = 'Ethio Concept Center Inquiry',
    bool isAmharic = true,
  }) async {
    final Uri uri = Uri(
      scheme: 'mailto',
      path: developerEmail,
      queryParameters: {'subject': subject},
    );

    bool launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!launched) {
        launched = await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('[ContactService] Email intent error: $e');
      try {
        launched = await launchUrl(uri);
      } catch (_) {
        launched = false;
      }
    }

    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: developerEmail));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAmharic
                ? 'የኢሜይል አድራሻው ተቀድቷል፡ $developerEmail'
                : 'Email copied: $developerEmail',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          backgroundColor: const Color(0xFF0284C7),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  static Future<void> openTelegram(
    BuildContext context, {
    bool isAmharic = true,
  }) async {
    final Uri uri = Uri.parse(developerTelegramUrl);
    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[ContactService] Telegram launch error: $e');
      launched = false;
    }

    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: developerTelegram));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAmharic
                ? 'የቴሌግራም መለያ ተቀድቷል፡ $developerTelegram'
                : 'Telegram username copied: $developerTelegram',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          backgroundColor: const Color(0xFF0284C7),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }
}
