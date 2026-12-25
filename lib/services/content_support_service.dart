import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'offline_manager.dart';
import 'supabase_failover_service.dart';

class AppConfig {
  /// Primary Supabase URL & Publishable Key (supports GitHub Actions --dart-define or direct edit)
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://gkplltsmqtyzimgzvcys.supabase.co',
  );
  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_YRFFBPM1UHjk3kkjH5j_BA_PiTfdp7y',
  );

  /// Backward-compatible alias
  static String get supabaseAnonKey => supabasePublishableKey;

  /// Cloudflare Worker URL for Telegram Receipt Uploads (replace defaultValue with your deployed worker URL)
  static const String paymentWorkerBaseUrl = String.fromEnvironment(
    'PAYMENT_WORKER_URL',
    defaultValue: 'https://ethio-concept-payment-bot.smartx-ethiopia-dev.workers.dev/',
  );

  /// Direct Web Link for Price Plans & Packages page (replaces DB HTML)
  static const String pricePlanWebUrl = String.fromEnvironment(
    'PRICE_PLAN_WEB_URL',
    defaultValue: 'https://smartxethiopiadev-afk.github.io/Price-/',
  );

  /// Optional Backup Supabase Databases (Failover list if Primary hits quota or pauses).
  static const List<Map<String, String>> backupSupabaseEndpoints = [
    {
      'url': 'YOUR_BACKUP_SUPABASE_URL_2',
      'publishableKey': 'YOUR_BACKUP_PUBLISHABLE_KEY_2',
    },
  ];
}

/// Caches all Hugging Face links from the single common `learning_contents` table
/// (like banner caching) so repeated opens of PDFs, Questions, and Videos use 0 DB egress.
class ContentLinkCache {
  static const String _cachePrefix = 'cached_common_links_v1_g';
  static const String _cacheTimePrefix = 'cached_common_links_ts_v1_g';
  static const Duration _cacheTtl = Duration(hours: 6);

  static final Map<int, List<Map<String, dynamic>>> _memoryRows = {};

  static String _normSubj(String raw) {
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
    if (s.contains('ict') || s.contains('info') || s.contains('comp')) {
      return 'ict';
    }
    if (s.contains('sat') || s.contains('apt')) return 'sat';
    return s;
  }

  static String extractBestFileUrl(Map<String, dynamic> row) {
    for (final key in [
      'questions_url',
      'file_url',
      'pdf_url',
      'download_url',
      'video_url',
      'play_link',
    ]) {
      final val = (row[key] ?? '').toString().trim();
      if (val.isNotEmpty && val.toLowerCase() != 'null') {
        return val;
      }
    }
    return '';
  }

  static final Map<int, Future<List<Map<String, dynamic>>>> _inFlight = {};

  /// Asks the database for the newest links of [grade]. Calls made at the same
  /// moment share one request. Offline, the saved links are returned.
  static Future<List<Map<String, dynamic>>> refresh(int grade) {
    return _inFlight[grade] ??= getRowsForGrade(grade, forceRefresh: true)
        .whenComplete(() {
      _inFlight.remove(grade);
    });
  }

  /// Fetches and caches all active `learning_contents` link rows for [grade] once.
  static Future<List<Map<String, dynamic>>> getRowsForGrade(
    int grade, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _memoryRows.containsKey(grade) &&
        _memoryRows[grade]!.isNotEmpty) {
      return _memoryRows[grade]!;
    }

    final prefs = await SharedPreferences.getInstance();
    final cacheKey = '$_cachePrefix$grade';
    final tsKey = '$_cacheTimePrefix$grade';

    final cachedStr = prefs.getString(cacheKey);
    final cachedTs = prefs.getInt(tsKey) ?? 0;
    final bool isFresh = DateTime.now().millisecondsSinceEpoch - cachedTs <
        _cacheTtl.inMilliseconds;

    if (!forceRefresh && cachedStr != null && cachedStr.isNotEmpty && isFresh) {
      try {
        final list = (jsonDecode(cachedStr) as List<dynamic>)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        _memoryRows[grade] = list;
        return list;
      } catch (_) {}
    }

    final bool hasNet = await OfflineManager.isNetworkAvailable();
    if (hasNet) {
      try {
        final rows = await SupabaseFailoverService.runWithFailover(
          (c) => c
              .from('learning_contents')
              .select(
                'id, content_type, video_type, grade, stream, subject, unit_number, '
                'part_number, title, pdf_url, file_url, questions_url, download_url, '
                'video_url, play_link, thumbnail_url, cover_image_url, order_index',
              )
              .eq('is_active', true)
              .eq('grade', grade)
              .order('order_index', ascending: true)
              .timeout(const Duration(seconds: 6)),
        );

        final parsed = rows
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();

        if (parsed.isNotEmpty) {
          _memoryRows[grade] = parsed;
          await prefs.setString(cacheKey, jsonEncode(parsed));
          await prefs.setInt(tsKey, DateTime.now().millisecondsSinceEpoch);
          return parsed;
        }
      } catch (e) {
        debugPrint('[ContentLinkCache] Fetch notice for grade $grade: $e');
      }
    }

    if (cachedStr != null && cachedStr.isNotEmpty) {
      try {
        final list = (jsonDecode(cachedStr) as List<dynamic>)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        _memoryRows[grade] = list;
        return list;
      } catch (_) {}
    }

    return const [];
  }
  
  static Future<String?> resolveUrl({
    required String contentType,
    required int grade,
    required String subject,
    int? unitNumber,
    String? stream,
  }) async {
    final rows = await getRowsForGrade(grade);
    final normTargetSubj = _normSubj(subject);
    final normTargetType = contentType.trim().toLowerCase();
    final normTargetStream = (stream ?? '').trim().toLowerCase();

    // A link for the exact stream wins over a 'General' one.
    String? generalUrl;
    for (final row in rows) {
      final rowType =
          (row['content_type'] ?? '').toString().trim().toLowerCase();
      if (rowType != normTargetType) continue;

      final rowSubj = _normSubj((row['subject'] ?? '').toString());
      if (rowSubj != normTargetSubj &&
          !rowSubj.contains(normTargetSubj) &&
          !normTargetSubj.contains(rowSubj)) {
        continue;
      }

      if (unitNumber != null) {
        final rowUnit = (row['unit_number'] as num?)?.toInt() ?? 1;
        if (rowUnit != unitNumber) continue;
      }

      if (normTargetStream.isNotEmpty && normTargetStream != 'general') {
        final rowStream = (row['stream'] ?? '').toString().trim().toLowerCase();
        if (rowStream.isNotEmpty &&
            rowStream != 'general' &&
            rowStream != normTargetStream) {
          continue;
        }
      }

      final url = extractBestFileUrl(row);
      if (url.isEmpty) continue;
      final rowStream = (row['stream'] ?? '').toString().trim().toLowerCase();
      if (normTargetStream.isEmpty ||
          normTargetStream == 'general' ||
          rowStream == normTargetStream) {
        return url;
      }
      generalUrl ??= url;
    }
    return generalUrl;
  }

  static Future<void> clearAll() async {
    _memoryRows.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys().toList()) {
        if (k.startsWith(_cachePrefix) || k.startsWith(_cacheTimePrefix)) {
          await prefs.remove(k);
        }
      }
    } catch (_) {}
  }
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
  static SupabaseClient get _supabase => SupabaseFailoverService.client;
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
      await ContentLinkCache.getRowsForGrade(grade);
      final notes = await fetchShortNotes(grade: grade, subject: subject);
      for (final note in notes) {
        if (note.pdfUrl.isNotEmpty) {
          _pdfUrlCache[
                  _getCacheKey(note.grade, note.subject, note.unitNumber)] =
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

    // 1. Ask the database for the newest links (saved links are used offline).
    await ContentLinkCache.refresh(grade);
    final cachedFromCommon = await ContentLinkCache.resolveUrl(
      contentType: 'short_note',
      grade: grade,
      subject: subject,
      unitNumber: unitNumber,
    );
    if (cachedFromCommon != null && cachedFromCommon.isNotEmpty) {
      _pdfUrlCache[cacheKey] = cachedFromCommon;
      return cachedFromCommon;
    }

    // 2. Fallback direct query
    try {
      final cleanSubject = subject.trim();
      final normalized = _normalizeSubject(cleanSubject);

      var response = await _supabase
          .from('learning_contents')
          .select('pdf_url, file_url')
          .eq('content_type', 'short_note')
          .eq('grade', grade)
          .ilike('subject', cleanSubject)
          .eq('unit_number', unitNumber)
          .limit(1)
          .timeout(const Duration(seconds: 5));

      if (response.isEmpty && normalized != cleanSubject.toLowerCase()) {
        response = await _supabase
            .from('learning_contents')
            .select('pdf_url, file_url')
            .eq('content_type', 'short_note')
            .eq('grade', grade)
            .ilike('subject', normalized)
            .eq('unit_number', unitNumber)
            .limit(1)
            .timeout(const Duration(seconds: 5));
      }

      if (response.isNotEmpty) {
        final rawUrl = (response.first['pdf_url'] ??
                response.first['file_url'] ??
                '')
            .toString()
            .trim();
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

    // Check cached common links table first
    final cachedRows = await ContentLinkCache.getRowsForGrade(grade);
    final normTarget = _normalizeSubject(subject);
    final fromCommon = cachedRows
        .where((r) =>
            (r['content_type'] ?? '').toString().trim().toLowerCase() ==
                'short_note' &&
            _normalizeSubject((r['subject'] ?? '').toString()) == normTarget &&
            (unitNumber == null ||
                ((r['unit_number'] as num?)?.toInt() ?? 1) == unitNumber))
        .map((r) => ShortNoteModel.fromJson(r))
        .where((m) => m.pdfUrl.isNotEmpty)
        .toList();

    if (fromCommon.isNotEmpty) {
      _notesCache[cacheKey] = fromCommon;
      return fromCommon;
    }

    try {
      final cleanSubject = subject.trim();
      var query = _supabase
          .from('learning_contents')
          .select('grade, subject, unit_number, pdf_url, file_url')
          .eq('content_type', 'short_note')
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
  static SupabaseClient get _supabase => SupabaseFailoverService.client;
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
          .from('learning_contents')
          .select('*')
          .eq('content_type', 'price_plan')
          .eq('is_active', true)
          .order('updated_at', ascending: false)
          .limit(20);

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
        matched ??= resp.map((r) => Map<String, dynamic>.from(r)).firstWhere(
              (r) => r['grade'] == null,
              orElse: () => Map<String, dynamic>.from(resp.first),
            );

        final String pricePlanCol =
            matched['price_plan_html']?.toString().trim() ?? '';
        final String htmlCol = matched['html_content']?.toString().trim() ?? '';
        final String html = htmlCol.isNotEmpty ? htmlCol : pricePlanCol;
        if (html.trim().isNotEmpty) {
          await _cachePricePlan(html, grade: grade);
          return PricePlanResult(
            htmlContent: html,
            title: matched['title']?.toString(),
            grade: (matched['grade'] as num?)?.toInt() ?? grade,
            telegramUrl: matched['telegram_admin_url']?.toString() ?? '',
            bankInfo: matched['bank_account_info']?.toString() ?? '',
            isFromCache: false,
          );
        }
      }
    } catch (e) {
      debugPrint(
          '[PricePlanService] query learning_contents price_plan notice: $e');
    }

    try {
      final resp = await _supabase
          .from('learning_contents')
          .select('*')
          .inFilter('content_type', ['how_to_start', 'app_tutorial'])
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
      debugPrint(
          '[PricePlanService] query learning_contents tutorial fallback notice: $e');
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
        <div class="price">Contact Admin</div>
      </div>
      <p class="desc">ሁሉንም ቪዲዮዎች፣ ማጠቃለያ ማስታወሻዎች እና ልምምድ ፈተናዎች</p>
      <div class="features">✓ Full Video Lessons &nbsp;•&nbsp; ✓ Short Notes &nbsp;•&nbsp; ✓ Offline Ready</div>
    </div>

    <div class="card featured">
      <span class="popular-tag">ተመራጭ (POPULAR)</span>
      <div class="row">
        <div class="title">$gradeLabel All Subjects Pack</div>
        <div class="price">Ask Admin</div>
      </div>
      <p class="desc">የክፍሉን ሁሉንም የትምህርት አይነቶች በሙሉ ያካተተ የተሟላ ጥቅል</p>
      <div class="features">✓ All Subjects & Units &nbsp;•&nbsp; ✓ Entrance Exam Mode &nbsp;•&nbsp; ✓ Offline Downloads</div>
    </div>

    <div class="bank-box">
      <div class="bank-title">💳 የክፍያ እና ማግበሪያ መመሪያ (Payment Guide)</div>
      <div class="bank-item">
        • የወቅቱን የክፍያ ተመን እና የባንክ አካውንት መረጃ ለማግኘት አድሚኑን ያነጋግሩ።<br/>
        • ከከፈሉ በኋላ በAccount ገጽ ላይ በPayment Receipt (+) ደረሰኝዎን ይላኩ።
      </div>
      <div class="note">* አድሚኑ ክፍያዎን ሲያጸድቅ በLogin በመግባት ፓኬጅዎን ማስከፈት ይችላሉ።</div>
    </div>
  </div>
</body>
</html>
''';
  }
}

class SupportContactConfig {
  final String name;
  final String email;
  final String telegramUrl;
  final String telegramHandle;
  final String phone;

  const SupportContactConfig({
    this.name = '',
    this.email = '',
    this.telegramUrl = '',
    this.telegramHandle = '',
    this.phone = '',
  });

  bool get hasAnyContact =>
      email.trim().isNotEmpty ||
      telegramUrl.trim().isNotEmpty ||
      telegramHandle.trim().isNotEmpty ||
      phone.trim().isNotEmpty;
}

/// Centralized Contact & Native App Launcher Service (DB-driven).
class ContactService {
  static Future<SupportContactConfig> fetchSupportContact() async {
    try {
      final online = await OfflineManager.isNetworkAvailable();
      if (!online) return const SupportContactConfig();

      final rows = await SupabaseFailoverService.client
          .from('learning_contents')
          .select(
              'title, telegram_admin_url, bank_account_info, link_url, summary')
          .inFilter(
              'content_type', ['how_to_start', 'price_plan', 'announcement'])
          .eq('is_active', true)
          .order('order_index', ascending: true)
          .limit(25)
          .timeout(const Duration(seconds: 5));

      String telegramUrl = '';
      String telegramHandle = '';
      String email = '';
      String phone = '';
      const String name = 'Student Support Team';

      for (final r in rows) {
        final tg = (r['telegram_admin_url'] ?? '').toString().trim();
        if (telegramUrl.isEmpty && tg.isNotEmpty) {
          telegramUrl = tg.startsWith('http')
              ? tg
              : 'https://t.me/${tg.replaceFirst('@', '')}';
          telegramHandle = tg.startsWith('http')
              ? '@${Uri.tryParse(tg)?.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => '') ?? ''}'
              : (tg.startsWith('@') ? tg : '@$tg');
          if (telegramHandle == '@') telegramHandle = '';
        }

        final combined =
            '${r['bank_account_info'] ?? ''}\n${r['summary'] ?? ''}';
        if (email.isEmpty) {
          final emailMatch =
              RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}')
                  .firstMatch(combined);
          if (emailMatch != null) email = emailMatch.group(0) ?? '';
        }
        if (phone.isEmpty) {
          final phoneMatch =
              RegExp(r'(?:\+251|0)[79]\d{8}').firstMatch(combined);
          if (phoneMatch != null) phone = phoneMatch.group(0) ?? '';
        }
      }

      return SupportContactConfig(
        name: name,
        email: email,
        telegramUrl: telegramUrl,
        telegramHandle: telegramHandle,
        phone: phone,
      );
    } catch (e) {
      debugPrint('[ContactService] fetchSupportContact notice: $e');
      return const SupportContactConfig();
    }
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
      await Clipboard.setData(ClipboardData(text: phone));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAmharic
                ? 'የስልክ ቁጥሩ ተቀድቷል፡ $phone'
                : 'Phone number copied: $phone',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  static Future<void> emailSupport(
    BuildContext context, {
    required String email,
    String subject = 'Ethio Concept Center Inquiry',
    bool isAmharic = true,
  }) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty) return;
    final Uri uri = Uri(
      scheme: 'mailto',
      path: cleanEmail,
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
      await Clipboard.setData(ClipboardData(text: cleanEmail));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAmharic
                ? 'የኢሜይል አድራሻው ተቀድቷል፡ $cleanEmail'
                : 'Email copied: $cleanEmail',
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
    String customUrl = '',
    bool isAmharic = true,
  }) async {
    final target = customUrl.trim();
    if (target.isEmpty) return;
    final normalizedUrl = target.startsWith('http')
        ? target
        : 'https://t.me/${target.replaceFirst('@', '')}';
    final Uri uri = Uri.parse(normalizedUrl);
    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[ContactService] Telegram launch error: $e');
      launched = false;
    }

    if (!launched) {
      await Clipboard.setData(ClipboardData(text: target));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAmharic
                ? 'የቴሌግራም መለያ ተቀድቷል፡ $target'
                : 'Telegram link copied: $target',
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