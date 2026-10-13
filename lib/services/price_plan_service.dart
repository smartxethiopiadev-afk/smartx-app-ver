import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'offline_manager.dart';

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
    this.telegramUrl = 'https://t.me/smart_x_help',
    this.bankInfo = '',
    this.isFromCache = false,
  });
}

class PricePlanService {
  static final SupabaseClient _supabase = Supabase.instance.client;
  static const String _cacheKeyPrefix = 'cached_price_plan_html_';

  /// Primary query for price plans from the `price_plans` database table.
  /// Falls back to `app_tutorials.price_plan_html` if `price_plans` table is empty or missing.
  static Future<PricePlanResult?> fetchPricePlan({int? grade, String? subject}) async {
    final bool hasConn = await OfflineManager.isNetworkAvailable();

    if (!hasConn) {
      // Device is offline
      final cached = await getCachedPricePlan(grade: grade);
      if (cached != null) {
        return PricePlanResult(
          htmlContent: cached,
          isFromCache: true,
        );
      }
      return null;
    }

    // 1. Try querying dedicated `price_plans` table
    try {
      var query = _supabase.from('price_plans').select('*').eq('is_active', true);
      
      if (grade != null) {
        final List<dynamic> rows = await query.order('created_at', ascending: false);
        if (rows.isNotEmpty) {
          // Look for matching grade first
          final matchingRow = rows.firstWhere(
            (r) => r['grade'] == grade,
            orElse: () => rows.firstWhere(
              (r) => r['grade'] == null,
              orElse: () => rows.first,
            ),
          );

          final String html = matchingRow['html_content']?.toString() ??
              matchingRow['price_plan_html']?.toString() ??
              '';

          if (html.trim().isNotEmpty) {
            await _cachePricePlan(html, grade: grade);
            return PricePlanResult(
              htmlContent: html,
              title: matchingRow['title']?.toString(),
              grade: matchingRow['grade'] as int?,
              telegramUrl: matchingRow['telegram_url']?.toString() ?? 'https://t.me/smart_x_help',
              bankInfo: matchingRow['bank_info']?.toString() ?? '',
              isFromCache: false,
            );
          }
        }
      } else {
        final List<dynamic> rows = await query.limit(5);
        if (rows.isNotEmpty) {
          final first = rows.first;
          final String html = first['html_content']?.toString() ??
              first['price_plan_html']?.toString() ??
              '';
          if (html.trim().isNotEmpty) {
            await _cachePricePlan(html, grade: grade);
            return PricePlanResult(
              htmlContent: html,
              title: first['title']?.toString(),
              grade: first['grade'] as int?,
              telegramUrl: first['telegram_url']?.toString() ?? 'https://t.me/smart_x_help',
              bankInfo: first['bank_info']?.toString() ?? '',
              isFromCache: false,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[PricePlanService] query price_plans table notice: $e');
    }

    // 2. Fallback to `app_tutorials` table if `price_plans` has not been populated yet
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
            telegramUrl: resp['telegram_admin_url']?.toString() ?? 'https://t.me/smart_x_help',
            bankInfo: resp['bank_account_info']?.toString() ?? '',
            isFromCache: false,
          );
        }
      }
    } catch (e) {
      debugPrint('[PricePlanService] query app_tutorials fallback notice: $e');
    }

    // Return cached if present
    final cached = await getCachedPricePlan(grade: grade);
    if (cached != null) {
      return PricePlanResult(htmlContent: cached, isFromCache: true);
    }

    // If completely empty, return the clean default white-theme template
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

  /// Default clean white-background HTML/CSS pricing template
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

  <!-- Plan Card 1: Single Subject -->
  <div style="background-color: #ffffff; border: 1.5px solid #e2e8f0; border-radius: 16px; padding: 14px; margin-bottom: 12px; box-shadow: 0 4px 12px rgba(0,0,0,0.03);">
    <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 6px;">
      <h3 style="font-size: 15px; font-weight: 800; color: #0284c7; margin: 0;">1 Subject Full Course</h3>
      <span style="font-size: 16px; font-weight: 900; color: #0f172a;">250 ETB</span>
    </div>
    <p style="font-size: 12px; color: #64748b; margin: 0 0 8px 0;">ሁሉንም ቪዲዮዎች፣ ማጠቃለያ ማስታወሻዎች እና ፈተናዎች</p>
    <div style="background-color: #f8fafc; border-radius: 8px; padding: 6px 10px; font-size: 11px; color: #334155;">
      ✓ Full Video Lessons • ✓ Worksheets with Solutions • ✓ Lifetime Access
    </div>
  </div>

  <!-- Plan Card 2: All Subjects (Recommended) -->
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

  <!-- Payment Instructions Box -->
  <div style="background-color: #f8fafc; border: 1px solid #cbd5e1; border-radius: 14px; padding: 12px; margin-bottom: 14px;">
    <div style="font-size: 12px; font-weight: 800; color: #0f172a; margin-bottom: 6px;">💳 የክፍያ አማራጮች (Bank Accounts):</div>
    <div style="font-size: 11.5px; color: #334155; line-height: 1.6;">
      • <b>Telebirr:</b> 0911223344 (Habtamu Y.)<br/>
      • <b>CBE (ንግድ ባንክ):</b> 1000123456789 (Ethio Concept Center)
    </div>
    <div style="margin-top: 6px; font-size: 10.5px; color: #64748b;">
      * ክፍያ ከፈጸሙ በኋላ ደረሰኙን ወይም ስልክ ቁጥርዎን በቴሌግራም ይላኩልን፤ ወዲያውኑ ይከፈታል።
    </div>
  </div>

  <!-- Telegram Contact Button -->
  <div style="text-align: center;">
    <a href="https://t.me/smart_x_help" style="display: block; background-color: #0088cc; color: #ffffff; text-decoration: none; font-size: 14px; font-weight: 800; padding: 12px 18px; border-radius: 14px; box-shadow: 0 4px 12px rgba(0,136,204,0.3);">
      💬 በቴሌግራም አድሚኑን አግኝ (Contact Admin)
    </a>
  </div>
</div>
''';
  }
}
