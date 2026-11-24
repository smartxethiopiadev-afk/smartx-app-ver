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
<div style="background-color: #ffffff; padding: 18px; border-radius: 20px; font-family: sans-serif; color: #0f172a;">
  <div style="text-align: center; margin-bottom: 16px;">
    <span style="background-color: #ecfdf5; color: #059669; font-size: 11px; font-weight: 800; padding: 4px 12px; border-radius: 12px; border: 1px solid #a7f3d0;">
      ETHIO CONCEPT CENTER PREMIUM
    </span>
    <h2 style="font-size: 20px; font-weight: 900; margin: 8px 0 4px 0; color: #0f172a;">
      $gradeLabel Learning Packages
    </h2>
    <p style="font-size: 12px; color: #64748b; margin: 0;">
      ክፍል 1 ነፃ ነው! የቀሪ ክፍሎችን በቴሌግራም ወይም በቀጥታ ባንክ ይክፈቱ
    </p>
  </div>
  <div style="background-color: #ffffff; border: 1.5px solid #e2e8f0; border-radius: 16px; padding: 14px; margin-bottom: 12px; box-shadow: 0 4px 12px rgba(0,0,0,0.03);">
    <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 6px;">
      <h3 style="font-size: 15px; font-weight: 800; color: #0284c7; margin: 0;">1 Subject Full Course</h3>
      <span style="font-size: 16px; font-weight: 900; color: #0f172a;">250 ETB</span>
    </div>
    <p style="font-size: 12px; color: #64748b; margin: 0 0 8px 0;">ሁሉንም ቪዲዮዎች፣ ማጠቃለያ ማስታወሻዎች እና ፈተናዎች</p>
    <div style="background-color: #f8fafc; border-radius: 8px; padding: 6px 10px; font-size: 11px; color: #334155;">
      ✓ Full Video Lessons • ✓ Short Notes • ✓ Lifetime Access
    </div>
  </div>
  <div style="background-color: #f0fdf4; border: 2px solid #10b981; border-radius: 16px; padding: 14px; margin-bottom: 12px; box-shadow: 0 6px 16px rgba(16,185,129,0.12);">
    <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 4px;">
      <div>
        <span style="background-color: #10b981; color: #ffffff; font-size: 9px; font-weight: 900; padding: 2px 6px; border-radius: 6px;">ተመራጭ (POPULAR)</span>
        <h3 style="font-size: 16px; font-weight: 900; color: #047857; margin: 4px 0 0 0;">$gradeLabel All Subjects Pack</h3>
      </div>
      <span style="font-size: 18px; font-weight: 900; color: #065f46;">700 ETB</span>
    </div>
    <p style="font-size: 12px; color: #475569; margin: 0 0 8px 0;">የክፍሉን ሁሉንም የትምህርት አይነቶች በሙሉ ያካተተ የተሟላ ጥቅል</p>
    <div style="background-color: #ffffff; border-radius: 8px; padding: 8px 10px; font-size: 11.5px; color: #065f46; font-weight: 600;">
      ✓ All Subjects & Units • ✓ Entrance/Matric Prep • ✓ Offline Video Downloads
    </div>
  </div>
  <div style="background-color: #f8fafc; border: 1px solid #cbd5e1; border-radius: 14px; padding: 12px; margin-bottom: 14px;">
    <div style="font-size: 12px; font-weight: 800; color: #0f172a; margin-bottom: 6px;">💳 የክፍያ አማራጮች (Payment Options):</div>
    <div style="font-size: 11.5px; color: #334155; line-height: 1.6;">
      • <b>Telebirr:</b> 09xxxxxxxx (Ethio Concept Center)<br/>
      • <b>CBE (ንግድ ባንክ):</b> 1000xxxxxxxxx (Ethio Concept Center)
    </div>
    <div style="margin-top: 6px; font-size: 10.5px; color: #64748b;">
      * ክፍያ ከፈጸሙ በኋላ በAccount ገጽ ላይ በPayment Receipt (+) ደረሰኝዎን ይላኩ።
    </div>
  </div>
</div>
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
