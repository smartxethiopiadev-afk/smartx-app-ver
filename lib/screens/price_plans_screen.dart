import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/content_support_service.dart';
import '../services/offline_manager.dart';
import 'feedback_report_screen.dart';

/// Standalone Full-Screen Page for Viewing Pricing Plans & Packages HTML/CSS edge-to-edge.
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
  static const String _supportTelegramUrl =
      'https://t.me/Ethioconcept_centerteam';

  bool _isLoading = true;
  bool _isWebViewReady = false;
  bool _isOffline = false;
  String _htmlContent = '';
  String _telegramUrl = '';
  bool _isFromCache = false;
  WebViewController? _webViewController;

  @override
  void initState() {
    super.initState();
    _initWebViewIfNeeded();
    _fetchPricingData();
  }

  void _initWebViewIfNeeded() {
    if (kIsWeb) {
      return;
    }
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _isWebViewReady = true);
            }
          },
          onNavigationRequest: (NavigationRequest request) async {
            final url = request.url;
            if (url == 'about:blank' ||
                url.startsWith('data:') ||
                url.startsWith('about:')) {
              return NavigationDecision.navigate;
            }
            final uri = Uri.tryParse(url);
            if (uri != null &&
                (uri.scheme == 'http' ||
                    uri.scheme == 'https' ||
                    uri.scheme == 'tel' ||
                    uri.scheme == 'mailto' ||
                    uri.scheme == 'tg')) {
              try {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } catch (_) {}
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
  }

  /// Ensures any database HTML/CSS snippet expands full-screen edge-to-edge cleanly.
  String _wrapFullScreenHtml(String rawHtml) {
    final trimmed = rawHtml.trim();
    if (trimmed.isEmpty) {
      return '';
    }

    final lower = trimmed.toLowerCase();
    const String fullBleedResetCss = '''
<style>
  html, body {
    width: 100% !important;
    min-height: 100vh !important;
    margin: 0 !important;
    padding: 0 !important;
    box-sizing: border-box !important;
    overflow-x: hidden !important;
  }
  *, *::before, *::after {
    box-sizing: border-box;
  }
</style>
''';

    // If admin saved a full HTML document, ensure viewport + edge-to-edge CSS are present
    if (lower.contains('<html') || lower.contains('<!doctype')) {
      String doc = trimmed;
      if (!lower.contains('name="viewport"') &&
          !lower.contains("name='viewport'")) {
        doc = doc.replaceFirst(
          RegExp(r'<head[^>]*>', caseSensitive: false),
          '<head>\n<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">',
        );
      }
      if (lower.contains('</head>')) {
        doc = doc.replaceFirst(
          RegExp(r'</head>', caseSensitive: false),
          '$fullBleedResetCss</head>',
        );
      }
      return doc;
    }

    // Wrap HTML snippet in full-viewport responsive HTML5 shell
    return '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  $fullBleedResetCss
  <style>
    body {
      background-color: #ffffff;
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Noto Sans Ethiopic', sans-serif;
      color: #0f172a;
      line-height: 1.5;
    }
    body > div:first-child {
      width: 100% !important;
      min-height: 100vh !important;
      border-radius: 0 !important;
    }
  </style>
</head>
<body>
$trimmed
</body>
</html>
''';
  }

  void _loadHtmlIntoWebView(String html) {
    if (kIsWeb || _webViewController == null || html.trim().isEmpty) {
      return;
    }
    setState(() => _isWebViewReady = false);
    _webViewController!.loadHtmlString(_wrapFullScreenHtml(html));
  }

  /// Fetches price plan HTML/CSS from database
  Future<void> _fetchPricingData() async {
    if (!mounted) {
      return;
    }
    setState(() => _isLoading = true);

    final bool hasConn = await OfflineManager.isNetworkAvailable();

    if (!hasConn) {
      final cached =
          await PricePlanService.getCachedPricePlan(grade: widget.grade);
      if (mounted) {
        final resolvedHtml =
            (cached != null && cached.trim().isNotEmpty) ? cached : '';
        setState(() {
          _isLoading = false;
          _isOffline = true;
          _htmlContent = resolvedHtml;
          _isFromCache = resolvedHtml.isNotEmpty;
        });
        if (resolvedHtml.isNotEmpty) {
          _loadHtmlIntoWebView(resolvedHtml);
        }
      }
      return;
    }

    try {
      final plan = await PricePlanService.fetchPricePlan(
        grade: widget.grade,
        subject: widget.subject,
      );

      if (mounted) {
        final String resolvedHtml =
            (plan != null && plan.htmlContent.trim().isNotEmpty)
                ? plan.htmlContent
                : '';
        setState(() {
          _isLoading = false;
          _isOffline = false;
          _htmlContent = resolvedHtml;
          _telegramUrl = plan?.telegramUrl ?? '';
          _isFromCache = plan?.isFromCache ?? false;
        });
        if (resolvedHtml.isNotEmpty) {
          _loadHtmlIntoWebView(resolvedHtml);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _htmlContent = '';
        });
      }
    }
  }

  Future<void> _openSupportAction() async {
    final targetUrl = _telegramUrl.trim().startsWith('http')
        ? _telegramUrl.trim()
        : _supportTelegramUrl;
    final Uri uri = Uri.parse(targetUrl);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {}
    if (!mounted) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FeedbackReportScreen(
          isDarkMode: !widget.isLight,
          languageCode: widget.languageCode,
          initialTabIndex: 1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAm = widget.languageCode == 'am';
    final Color bgColor =
        widget.isLight ? Colors.white : const Color(0xFF0B132B);
    final Color textColor =
        widget.isLight ? const Color(0xFF0F172A) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor:
            widget.isLight ? Colors.white : const Color(0xFF0F172A),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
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
              width: 30,
              height: 30,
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
                    isAm ? 'የዋጋ ዝርዝር እና ፓኬጆች' : 'Pricing Plans & Packages',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (widget.grade != null)
                    Text(
                      isAm ? 'ክፍል ${widget.grade}' : 'Grade ${widget.grade}',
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
            icon: const Icon(Icons.support_agent_rounded, size: 22),
            color: const Color(0xFF10B981),
            tooltip: isAm ? 'እርዳታ' : 'Support',
            onPressed: _openSupportAction,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 22),
            color: const Color(0xFF0284C7),
            tooltip: isAm ? 'አድስ' : 'Refresh',
            onPressed: _fetchPricingData,
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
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
            : _htmlContent.trim().isEmpty
                ? (_isOffline
                    ? _buildOfflineNoDataView(isAm)
                    : _buildNoPricingConfiguredView(isAm))
                : _buildFullScreenHtmlView(isAm),
      ),
    );
  }

  /// Renders HTML/CSS across the full screen width and height edge-to-edge.
  Widget _buildFullScreenHtmlView(bool isAm) {
    return Column(
      children: [
        if (_isFromCache)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            color: const Color(0xFFFEF3C7),
            child: Row(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  size: 16,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAm
                        ? 'ከዚህ ቀደም የተቀመጠ የዋጋ ዝርዝር (Offline Cached)'
                        : 'Displaying offline cached pricing plans',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: (!kIsWeb && _webViewController != null)
              ? Stack(
                  fit: StackFit.expand,
                  children: [
                    WebViewWidget(controller: _webViewController!),
                    if (!_isWebViewReady)
                      const Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Color(0xFF0284C7),
                        ),
                      ),
                  ],
                )
              : Container(
                  width: double.infinity,
                  height: double.infinity,
                  color: Colors.white,
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: SizedBox(
                      width: double.infinity,
                      child: HtmlWidget(
                        _htmlContent,
                        textStyle: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF0F172A),
                          fontSize: 13.5,
                        ),
                        onTapUrl: (url) async {
                          final uri = Uri.tryParse(url);
                          if (uri != null && await canLaunchUrl(uri)) {
                            await launchUrl(uri,
                                mode: LaunchMode.externalApplication);
                            return true;
                          }
                          return false;
                        },
                      ),
                    ),
                  ),
                ),
        ),
      ],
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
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

  /// Shown online when admin has not published any active pricing plan in the database yet
  Widget _buildNoPricingConfiguredView(bool isAm) {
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
                color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.payments_outlined,
                size: 40,
                color: Color(0xFF0284C7),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isAm ? 'የዋጋ ዝርዝር ገና አልተለቀቀም' : 'Pricing Plans Not Published Yet',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: widget.isLight ? const Color(0xFF0F172A) : Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isAm
                  ? 'ወቅታዊ የፓኬጅ እና የዋጋ መረጃዎች በአድሚኑ ሲጫኑ እዚህ በቀጥታ ይታያሉ። ለበለጠ መረጃ በቴሌግራም @Ethioconcept_centerteam ያነጋግሩ።'
                  : 'Official package pricing will appear here once published by the administrator. Contact support on Telegram @Ethioconcept_centerteam.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: const Color(0xFF64748B),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: _fetchPricingData,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    isAm ? 'አድስ (Refresh)' : 'Refresh',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _openSupportAction,
                  icon: const Icon(Icons.support_agent_rounded,
                      size: 18, color: Color(0xFF10B981)),
                  label: Text(
                    isAm ? 'እርዳታ' : 'Support',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: const Color(0xFF10B981),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF10B981)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}