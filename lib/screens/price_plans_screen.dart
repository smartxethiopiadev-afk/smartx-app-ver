import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/offline_manager.dart';
import '../services/price_plan_service.dart';

/// Standalone Full-Screen Page for Viewing Pricing Plans & Subscriptions
/// Exclusively queries the `app_tutorials` database table as requested.
class PricePlansScreen extends StatefulWidget {
  final int? grade;
  final String? subject;
  final int? unitNumber;
  final bool isLight;
  final String languageCode;

  const PricePlansScreen({
    super.key,
    this.grade,
    this.subject,
    this.unitNumber,
    this.isLight = false,
    this.languageCode = 'am',
  });

  /// Convenient static navigation helper
  static Future<void> open(
    BuildContext context, {
    int? grade,
    String? subject,
    int? unitNumber,
    bool isLight = false,
    String languageCode = 'am',
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => PricePlansScreen(
          grade: grade,
          subject: subject,
          unitNumber: unitNumber,
          isLight: isLight,
          languageCode: languageCode,
        ),
      ),
    );
  }

  @override
  State<PricePlansScreen> createState() => _PricePlansScreenState();
}

class _PricePlansScreenState extends State<PricePlansScreen> {
  bool _isLoading = true;
  bool _isOffline = false;
  String _htmlContent = '';
  String _telegramUrl = 'https://t.me/ECC_PaymentBot';
  String _bankInfo = '';
  bool _isFromCache = false;
  String _userPhoneNumber = '';
  String _userName = '';

  @override
  void initState() {
    super.initState();
    _loadUserMetadata();
    _fetchPricingData();
  }

  Future<void> _loadUserMetadata() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() {
          _userPhoneNumber = prefs.getString('user_phone') ??
              prefs.getString('phone_number') ??
              prefs.getString('auth_phone') ??
              '';
          _userName = prefs.getString('user_name') ??
              prefs.getString('student_name') ??
              '';
        });
      }
    } catch (_) {}
  }

  /// Fetches price plan exclusively from `app_tutorials` table
  Future<void> _fetchPricingData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final bool hasConn = await OfflineManager.isNetworkAvailable();

    if (!hasConn) {
      // Offline mode: attempt to load cached HTML from previous online visit
      final cached = await PricePlanService.getCachedPricePlan(grade: widget.grade);
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isOffline = true;
          if (cached != null && cached.trim().isNotEmpty) {
            _htmlContent = cached;
            _isFromCache = true;
          } else {
            _htmlContent = '';
            _isFromCache = false;
          }
        });
      }
      return;
    }

    // Online: query app_tutorials table via PricePlanService
    try {
      final plan = await PricePlanService.fetchPricePlan(
        grade: widget.grade,
        subject: widget.subject,
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
          _isOffline = false;
          if (plan != null && plan.htmlContent.trim().isNotEmpty) {
            _htmlContent = plan.htmlContent;
            _telegramUrl = plan.telegramUrl.isNotEmpty
                ? plan.telegramUrl
                : 'https://t.me/ECC_PaymentBot';
            _bankInfo = plan.bankInfo;
            _isFromCache = plan.isFromCache;
          } else {
            _htmlContent = PricePlanService.getDefaultWhitePricingHtml(grade: widget.grade);
            _isFromCache = false;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _htmlContent = PricePlanService.getDefaultWhitePricingHtml(grade: widget.grade);
        });
      }
    }
  }

  Future<void> _launchTelegram() async {
    final Uri uri = Uri.parse(_telegramUrl);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.languageCode == 'am'
                  ? 'ቴሌግራም መክፈት አልተቻለም። አድሚን: @HabIT_Dev'
                  : 'Could not open Telegram. Admin: @HabIT_Dev',
            ),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.languageCode == 'am'
                    ? '$label ተገልብጧል!'
                    : '$label copied to clipboard!',
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final Color bgColor = widget.isLight ? const Color(0xFFF8FAFC) : const Color(0xFF0B132B);
    final Color cardBg = widget.isLight ? Colors.white : const Color(0xFF1E293B);
    final Color textColor = widget.isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color subColor = widget.isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: widget.isLight ? Colors.white : const Color(0xFF0F172A),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: textColor,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                image: const DecorationImage(
                  image: AssetImage('assets/images/app_logo.png'),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Ethio Concept Center',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  Text(
                    isAm ? 'የዋጋ ዝርዝር እና ፓኬጆች' : 'Pricing Plans & Packages',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF0284C7),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 22),
            color: const Color(0xFF0284C7),
            tooltip: isAm ? 'አድስ' : 'Refresh',
            onPressed: _fetchPricingData,
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Color(0xFF0284C7),
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Loading pricing plans...',
                      style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              )
            : _isOffline && _htmlContent.isEmpty
                ? _buildOfflineNoDataView(isAm)
                : _buildContent(isAm, cardBg, textColor, subColor),
      ),
    );
  }

  /// Full offline view when no internet is active and no cached prices exist
  Widget _buildOfflineNoDataView(bool isAm) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                size: 42,
                color: Color(0xFFEF4444),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isAm ? 'ኢንተርኔት የለም' : 'No Internet Connection',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: widget.isLight ? const Color(0xFF0F172A) : Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isAm
                  ? 'የዋጋ ዝርዝሩንና የፓኬጅ መረጃዎችን ከዳታቤዝ ለማየት እባክዎን የሞባይል ዳታዎን ወይም ዋይፋይ ያብሩ።'
                  : 'To view latest price plans and package details from the database, please turn on your mobile data or Wi-Fi connection.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: const Color(0xFF64748B),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _fetchPricingData,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: Text(
                isAm ? 'ዳታ አብርቻለሁ • ድጋሚ ሞክር' : 'Data is On • Retry',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Main scrollable content view
  Widget _buildContent(bool isAm, Color cardBg, Color textColor, Color subColor) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // 1. Offline cached notification banner
        if (_isFromCache)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 18,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAm
                        ? 'ከዚህ ቀደም የተቀመጠ የዋጋ ዝርዝር (Offline Cached Plan)'
                        : 'Displaying offline cached pricing plans',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ),
              ],
            ),
          ),

        // 2. Student Context & Grade Pill
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.person_rounded,
                  color: Color(0xFF0284C7),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _userName.isNotEmpty
                          ? _userName
                          : (isAm ? 'የተማሪ መለያ' : 'Student Account'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    Text(
                      _userPhoneNumber.isNotEmpty
                          ? _userPhoneNumber
                          : (isAm ? 'ስልክ ቁጥር ተመዝግቧል' : 'Registered Device'),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.grade != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isAm ? 'ክፍል ${widget.grade}' : 'Grade ${widget.grade}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 3. Rich HTML/CSS Card from `app_tutorials` table
        // Encapsulated in a clean white container with rounded corners as requested
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFE2E8F0),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: HtmlWidget(
            _htmlContent,
            textStyle: GoogleFonts.plusJakartaSans(
              color: const Color(0xFF0F172A),
              fontSize: 13,
            ),
            customStylesBuilder: (element) {
              if (element.classes.contains('card') ||
                  element.classes.contains('package')) {
                return {'background-color': '#FFFFFF'};
              }
              return null;
            },
            onTapUrl: (url) async {
              final uri = Uri.parse(url);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
                return true;
              }
              return false;
            },
          ),
        ),

        const SizedBox(height: 16),

        // 4. CBE / Telebirr Payment Accounts (Quick Copy)
        _buildPaymentAccountsCard(isAm, cardBg, textColor, subColor),

        const SizedBox(height: 16),

        // 5. Contact Admin on Telegram Button (Primary CTA)
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            onPressed: _launchTelegram,
            icon: const Icon(Icons.send_rounded, size: 20),
            label: Text(
              isAm
                  ? 'አድሚኑን በቴሌግራም አግኝና አስከፍት'
                  : 'Contact Admin on Telegram to Activate',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
            ),
          ),
        ),

        const SizedBox(height: 10),

        // Note: No continue button as requested
        Center(
          child: Text(
            isAm
                ? 'ክፍያ ከፈጸሙ በኋላ ደረሰኙን ለቴሌግራም አድሚናችን ይላኩ'
                : 'After payment, send the screenshot/receipt to our Telegram admin',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              color: subColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  /// Payment Accounts Card with copy buttons
  Widget _buildPaymentAccountsCard(
    bool isAm,
    Color cardBg,
    Color textColor,
    Color subColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_rounded,
                color: Color(0xFF10B981),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                isAm ? 'የክፍያ አማራጮች (Payment Methods)' : 'Payment Options',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ],
          ),
          if (_bankInfo.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _bankInfo,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),

          // CBE Account
          _buildBankRow(
            bankName: 'Commercial Bank of Ethiopia (CBE)',
            accountNumber: '1000345678901',
            accountName: 'Ethio Concept Center / Habtamu Y.',
            badgeColor: const Color(0xFF9333EA),
            isAm: isAm,
            textColor: textColor,
            subColor: subColor,
          ),

          const Divider(height: 16),

          // Telebirr Account
          _buildBankRow(
            bankName: 'Telebirr',
            accountNumber: '0911223344',
            accountName: 'Habtamu Yifiru',
            badgeColor: const Color(0xFF0284C7),
            isAm: isAm,
            textColor: textColor,
            subColor: subColor,
          ),
        ],
      ),
    );
  }

  Widget _buildBankRow({
    required String bankName,
    required String accountNumber,
    required String accountName,
    required Color badgeColor,
    required bool isAm,
    required Color textColor,
    required Color subColor,
  }) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 36,
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                bankName,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: subColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                accountNumber,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                accountName,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  color: subColor,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.copy_rounded, size: 18),
          color: const Color(0xFF0284C7),
          tooltip: isAm ? 'ኮፒ አድርግ' : 'Copy Number',
          onPressed: () => _copyToClipboard(accountNumber, bankName),
        ),
      ],
    );
  }
}
