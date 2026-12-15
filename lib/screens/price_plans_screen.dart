import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/content_support_service.dart';
import '../services/offline_manager.dart';
import 'feedback_report_screen.dart';

/// Standalone Full-Screen Page for Viewing Pricing Plans & Packages via direct Web Link.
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
  bool _hasLoadError = false;
  WebViewController? _webViewController;
  Uri? _targetUri;

  @override
  void initState() {
    super.initState();
    _targetUri = _buildTargetUri();
    _initWebViewIfNeeded();
    _loadPricingWebPage();
  }

  Uri? _buildTargetUri() {
    final raw = AppConfig.pricePlanWebUrl.trim();
    final base = Uri.tryParse(raw);
    if (base == null || !(base.scheme == 'http' || base.scheme == 'https')) {
      return null;
    }

    final params = Map<String, String>.from(base.queryParameters);
    if (widget.grade != null) {
      params.putIfAbsent('grade', () => '${widget.grade}');
    }
    params.putIfAbsent('lang', () => widget.languageCode);
    params.putIfAbsent('theme', () => widget.isLight ? 'light' : 'dark');

    return base.replace(queryParameters: params);
  }

  void _initWebViewIfNeeded() {
    if (kIsWeb) {
      return;
    }
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(
        widget.isLight ? Colors.white : const Color(0xFF0B132B),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _isLoading = true;
                _hasLoadError = false;
              });
            }
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() {
                _isLoading = false;
                _isWebViewReady = true;
              });
            }
          },
          onWebResourceError: (WebResourceError error) {
            if ((error.isForMainFrame ?? true) && mounted) {
              setState(() {
                _isLoading = false;
                _hasLoadError = true;
              });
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
            if (uri == null) {
              return NavigationDecision.navigate;
            }

            // Keep navigation inside the WebView if it stays on our Price Plan host
            if (_targetUri != null &&
                (uri.scheme == 'http' || uri.scheme == 'https') &&
                uri.host.toLowerCase() == _targetUri!.host.toLowerCase()) {
              return NavigationDecision.navigate;
            }

            // Launch Telegram, phone, email, or external URLs outside the app
            if (uri.scheme == 'http' ||
                uri.scheme == 'https' ||
                uri.scheme == 'tel' ||
                uri.scheme == 'mailto' ||
                uri.scheme == 'tg') {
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
  
  
  Future<void> _loadPricingWebPage() async {
    if (!mounted) {
      return;
    }

    setState(() {
      _isLoading = true;
      _hasLoadError = false;
      _isOffline = false;
    });

    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (!mounted) {
      return;
    }

    if (!hasConn) {
      setState(() {
        _isLoading = false;
        _isOffline = true;
      });
      return;
    }

    final uri = _targetUri;
    if (uri == null) {
      setState(() {
        _isLoading = false;
        _hasLoadError = true;
      });
      return;
    }

    if (kIsWeb || _webViewController == null) {
      setState(() {
        _isLoading = false;
        _isWebViewReady = true;
      });
      return;
    }

    try {
      setState(() => _isWebViewReady = false);
      await _webViewController!.loadRequest(uri);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasLoadError = true;
        });
      }
    }
  }

  Future<void> _openInExternalBrowser() async {
    final uri = _targetUri;
    if (uri == null) {
      return;
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) {
        return;
      }
      final isAm = widget.languageCode == 'am';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm
                ? 'ገጹን በ Browser መክፈት አልተቻለም።'
                : 'Could not open link in external browser.',
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openSupportAction() async {
    final Uri uri = Uri.parse(_supportTelegramUrl);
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
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
            color: textColor,
            tooltip: isAm ? 'በ Browser ክፈት' : 'Open in Browser',
            onPressed: _openInExternalBrowser,
          ),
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
            onPressed: _loadPricingWebPage,
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: _isOffline
            ? _buildOfflineNoDataView(isAm)
            : _hasLoadError
                ? _buildLoadErrorView(isAm)
                : _buildWebContentView(isAm),
      ),
    );
  }
  
  
  Widget _buildWebContentView(bool isAm) {
    if (kIsWeb || _webViewController == null) {
      return _buildWebPlatformView(isAm);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: _webViewController!),
        if (_isLoading || !_isWebViewReady)
          Container(
            color: (widget.isLight ? Colors.white : const Color(0xFF0B132B))
                .withValues(alpha: 0.92),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Color(0xFF0284C7),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isAm
                        ? 'የዋጋ ዝርዝር ገጹን በመጫን ላይ...'
                        : 'Loading pricing plans...',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildWebPlatformView(bool isAm) {
    final Color textColor =
        widget.isLight ? const Color(0xFF0F172A) : Colors.white;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.language_rounded,
                size: 42,
                color: Color(0xFF0284C7),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isAm ? 'የዋጋ ዝርዝር እና ፓኬጆች' : 'Pricing Plans & Packages',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isAm
                  ? 'ወቅታዊ የፓኬጅ ዝርዝር እና የክፍያ መመሪያዎችን በቀጥታ በድረ-ገጹ ላይ ይመልከቱ።'
                  : 'Open the official pricing and payment guide page in your browser.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: const Color(0xFF64748B),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _openInExternalBrowser,
              icon: const Icon(Icons.open_in_new_rounded, size: 19),
              label: Text(
                isAm ? 'የዋጋ ዝርዝሩን ክፈት' : 'Open Pricing Page',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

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
                  ? 'የዋጋ ዝርዝሩንና የፓኬጅ መረጃዎችን ለማየት እባክዎን የሞባይል ዳታዎን ወይም ዋይፋይ ያብሩ።'
                  : 'To view latest price plans and package details, please turn on your mobile data or Wi-Fi connection.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: const Color(0xFF64748B),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadPricingWebPage,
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
  
  
Widget _buildLoadErrorView(bool isAm) {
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
              isAm
                  ? 'የዋጋ ዝርዝር ገጹን መክፈት አልተቻለም'
                  : 'Unable to Load Pricing Page',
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
                  ? 'እባክዎ ግንኙነትዎን አረጋግጠው እንደገና ይሞክሩ ወይም በ Browser ይክፈቱ። ለእርዳታ @Ethioconcept_centerteam ያውሩን።'
                  : 'Please check your internet connection and retry, or open the page in your browser.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: const Color(0xFF64748B),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: _loadPricingWebPage,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    isAm ? 'እንደገና ሞክር' : 'Retry',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _openInExternalBrowser,
                  icon: const Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: Color(0xFF0284C7),
                  ),
                  label: Text(
                    isAm ? 'በ Browser ክፈት' : 'Open Browser',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: const Color(0xFF0284C7),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF0284C7)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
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

