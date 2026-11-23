import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../screens/feedback_report_screen.dart';
import '../services/device_service.dart';
import '../services/offline_manager.dart';
import '../services/price_plan_service.dart';
import '../services/subscription_service.dart';
import 'friendly_error_card.dart';

class UpgradeTelegramModal extends StatefulWidget {
  final int grade;
  final String? packageName;
  final String? subject;
  final int? unitNumber;
  final String? unitTitle;
  final String languageCode;
  final bool isDarkMode;
  final VoidCallback? onPackageUnlocked;

  const UpgradeTelegramModal({
    super.key,
    required this.grade,
    this.packageName,
    this.subject,
    this.unitNumber,
    this.unitTitle,
    this.languageCode = 'en',
    this.isDarkMode = false,
    this.onPackageUnlocked,
  });

  static Future<void> show(
    BuildContext context, {
    required int grade,
    String? packageName,
    String? subject,
    int? unitNumber,
    String? unitTitle,
    String languageCode = 'en',
    bool isDarkMode = false,
    VoidCallback? onPackageUnlocked,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => UpgradeTelegramModal(
        grade: grade,
        packageName: packageName,
        subject: subject,
        unitNumber: unitNumber,
        unitTitle: unitTitle,
        languageCode: languageCode,
        isDarkMode: isDarkMode,
        onPackageUnlocked: onPackageUnlocked,
      ),
    );
  }

  @override
  State<UpgradeTelegramModal> createState() => _UpgradeTelegramModalState();
}

class _UpgradeTelegramModalState extends State<UpgradeTelegramModal> {
  String _studentName = '';
  String _studentPhone = '';
  String _deviceId = '';
  bool _isLoading = true;
  bool _isOffline = false;
  bool _isVerifying = false;
  String _htmlContent = '';
  String _telegramUrl = '';

  final TextEditingController _phoneVerifyController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  bool _showPhoneVerifySheet = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _phoneVerifyController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _isOffline = false;
    });

    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_fullName') ??
        prefs.getString('user_name') ??
        '';
    final phone = prefs.getString('user_phoneNumber') ??
        prefs.getString('phone_number') ??
        '';
    final devId = await DeviceService.getDeviceId();

    _nameController.text = name;
    _phoneVerifyController.text = phone;
    _studentName = name.isNotEmpty ? name : 'Ethio Concept Student';
    _studentPhone = phone;
    _deviceId = devId;

    final bool hasConn = await OfflineManager.isNetworkAvailable();
    if (!hasConn) {
      final cachedHtml = await PricePlanService.getCachedPricePlan(grade: widget.grade);
      if (mounted) {
        setState(() {
          _isOffline = true;
          _isLoading = false;
          _htmlContent = cachedHtml ?? '';
        });
      }
      return;
    }

    final result = await PricePlanService.fetchPricePlan(
      grade: widget.grade,
      subject: widget.subject,
    );

    if (mounted) {
      setState(() {
        _isLoading = false;
        _isOffline = false;
        _htmlContent = result?.htmlContent ?? PricePlanService.getDefaultWhitePricingHtml(grade: widget.grade);
        if (result?.telegramUrl != null && result!.telegramUrl.isNotEmpty) {
          _telegramUrl = result.telegramUrl;
        }
      });
    }
  }

  Future<void> _launchTelegramUrl(String? customUrl) async {
    final String cleanPhone = _studentPhone.isNotEmpty
        ? _studentPhone
        : (_phoneVerifyController.text.trim().isNotEmpty
            ? _phoneVerifyController.text.trim()
            : 'N/A');
    final String cleanName = _studentName.isNotEmpty
        ? _studentName
        : (_nameController.text.trim().isNotEmpty
            ? _nameController.text.trim()
            : 'Ethio Concept Student');

    final String message =
        "ሰላም ኢትዮ ኮንሰፕት ሴንተር አድሚን፣ የ Grade ${widget.grade} ክፍያ ፈጽሜ ማስከፈት እፈልጋለሁ። የተማሪ ስም: $cleanName፣ ስልክ ቁጥር: $cleanPhone፣ የመሳሪያ ID: $_deviceId።";

    final encodedMsg = Uri.encodeComponent(message);
    String base = (customUrl != null && customUrl.isNotEmpty) ? customUrl : _telegramUrl;
    if (base.isEmpty) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FeedbackReportScreen(
            isDarkMode: widget.isDarkMode,
            languageCode: widget.languageCode,
          ),
        ),
      );
      return;
    }

    if (!base.contains('?text=') && !base.contains('&text=')) {
      base = base.contains('?') ? '$base&text=$encodedMsg' : '$base?text=$encodedMsg';
    }

    final Uri targetUri = Uri.parse(base);

    try {
      if (await canLaunchUrl(targetUri)) {
        await launchUrl(targetUri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(targetUri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (!mounted) return;
      Clipboard.setData(ClipboardData(text: message));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.languageCode == 'am'
                ? 'መረጃው ተቀድቷል። እባክዎ የድጋፍ ገጹን ይጠቀሙ።'
                : 'Details copied! Please use our in-app support page.',
          ),
          backgroundColor: const Color(0xFF0088CC),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _verifySubscriptionOnline() async {
    final String phoneInput = _phoneVerifyController.text.replaceAll(RegExp(r'\s+'), '').trim();
    if (phoneInput.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.languageCode == 'am'
                ? 'እባክዎ የተመዘገቡበትን ስልክ ቁጥር ያስገቡ'
                : 'Please enter your registered phone number',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() {
      _isVerifying = true;
    });

    final DeviceBindingResult result = await SubscriptionService.syncWithSupabaseAndVerifyDevice(
      phoneInput,
      packageId: 'grade_${widget.grade}_all',
    );

    if (!mounted) return;
    setState(() {
      _isVerifying = false;
    });

    if (result.isAllowed) {
      await SubscriptionService.unlockGrade(widget.grade);

      if (mounted) {
        Navigator.of(context).pop();
        widget.onPackageUnlocked?.call();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.verified_rounded, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.languageCode == 'am'
                        ? 'እንኳን ደስ አለዎት! ፓኬጁ በተሳካ ሁኔታ ለዚህ ስልክ ተከፍቷል።'
                        : 'Success! Package unlocked and bound to this device.',
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else {
      FriendlyErrorCard.showErrorSnackBar(
        context,
        message: result.message ??
            (widget.languageCode == 'am'
                ? 'ምንም ንቁ ክፍያ አልተገኘም። እባክዎ መረጃዎን ያረጋግጡ።'
                : 'No active subscription found. Please check your details and try again.'),
        languageCode: widget.languageCode,
        onRetry: _verifySubscriptionOnline,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isLight = !widget.isDarkMode;
    final bool isAm = widget.languageCode == 'am';

    final Color bgColor = isLight ? Colors.white : const Color(0xFF0F172A);
    final Color cardBg = isLight ? const Color(0xFFF8FAFC) : const Color(0xFF1E293B);
    final Color borderColor = isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155);
    final Color textPrimary = isLight ? const Color(0xFF0F172A) : Colors.white;
    final Color textSecondary = isLight ? const Color(0xFF64748B) : const Color(0xFF94A3B8);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag Handle & Close Button Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const SizedBox(width: 32),
              Container(
                width: 44,
                height: 4.5,
                decoration: BoxDecoration(
                  color: isLight ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(
                  Icons.close_rounded,
                  size: 22,
                  color: textSecondary,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Main Scrollable Area
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF10B981)),
                  )
                : SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // If Offline Warning Banner
                        if (_isOffline && _htmlContent.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(18),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFFECACA)),
                            ),
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.wifi_off_rounded,
                                  size: 40,
                                  color: Color(0xFFDC2626),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  isAm
                                      ? 'የኢንተርኔት ግንኙነት (Mobile Data) ያብሩ'
                                      : 'Turn On Mobile Data or Wi-Fi',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF991B1B),
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isAm
                                      ? 'የዋጋ ዝርዝሮችን ከዳታቤዝ ለማምጣት እና አድሚኑን ለማግኘት እባክዎ ኢንተርኔት ያብሩ።'
                                      : 'An active internet connection is required to fetch live package pricing from database.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFFB91C1C),
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton.icon(
                                  onPressed: _loadData,
                                  icon: const Icon(Icons.refresh_rounded, size: 18),
                                  label: Text(isAm ? 'እንደገና ሞክር' : 'Retry Connection'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFDC2626),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else ...[
                          // Dynamic Rich HTML/CSS Renderer
                          Container(
                            decoration: BoxDecoration(
                              color: isLight ? Colors.white : const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: HtmlWidget(
                              _htmlContent.isNotEmpty
                                  ? _htmlContent
                                  : PricePlanService.getDefaultWhitePricingHtml(grade: widget.grade),
                              onTapUrl: (url) async {
                                if (url.startsWith('http://') || url.startsWith('https://')) {
                                  final Uri uri = Uri.parse(url);
                                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                                  return true;
                                }
                                return false;
                              },
                              customStylesBuilder: (element) {
                                if (element.classes.contains('price-card')) {
                                  return {
                                    'border-radius': '16px',
                                    'box-shadow': '0 4px 12px rgba(0,0,0,0.06)',
                                    'margin-bottom': '12px',
                                  };
                                }
                                return null;
                              },
                            ),
                          ),

                          const SizedBox(height: 14),

                          // In-App Support Card
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFA7F3D0)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF10B981),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.support_agent_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isAm ? 'ፈጣን የውስጥ ድጋፍ (Support)' : 'Fast In-App Support',
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF065F46),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isAm
                                            ? 'ስለ ክፍያ ወይም ማሻሻያ ጥያቄ ካለዎት በቀጥታ በመተግበሪያው ይላኩ'
                                            : 'Send any payment or activation inquiry directly inside the app',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF047857),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed: () => _launchTelegramUrl(null),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF10B981),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  ),
                                  child: Text(
                                    isAm ? 'ድጋፍ' : 'Help',
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Expandable Phone Verification
                          Center(
                            child: TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  _showPhoneVerifySheet = !_showPhoneVerifySheet;
                                });
                              },
                              icon: Icon(
                                _showPhoneVerifySheet
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.verified_user_outlined,
                                size: 18,
                                color: textSecondary,
                              ),
                              label: Text(
                                isAm
                                    ? 'አስቀድመው ከፍለዋል? ስልክዎን ያረጋግጡ'
                                    : 'Already Paid? Verify & Bind Phone',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: textSecondary,
                                ),
                              ),
                            ),
                          ),

                          if (_showPhoneVerifySheet) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: borderColor),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAm ? 'የተመዘገቡበት ስልክ ቁጥር:' : 'Registered Phone Number:',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _phoneVerifyController,
                                          keyboardType: TextInputType.phone,
                                          decoration: InputDecoration(
                                            hintText: '09xxxxxxxx',
                                            isDense: true,
                                            prefixIcon: const Icon(Icons.phone_rounded, size: 18),
                                            filled: true,
                                            fillColor: isLight ? Colors.white : const Color(0xFF0F172A),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(10),
                                              borderSide: BorderSide(color: borderColor),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        onPressed: _isVerifying ? null : _verifySubscriptionOnline,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF10B981),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        child: _isVerifying
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                              )
                                            : Text(
                                                isAm ? 'አረጋግጥ' : 'Verify',
                                                style: const TextStyle(fontWeight: FontWeight.w900),
                                              ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    isAm
                                        ? 'ክፍያዎን ከፈጸሙ በኋላ ስልክ ቁጥርዎን በማስገባት ለዚህ ስልክ ወዲያውኑ ማግበር ይችላሉ።'
                                        : 'After payment, enter your phone number to immediately bind and unlock this phone.',
                                    style: TextStyle(fontSize: 11, color: textSecondary),
                                  ),
                                  if (_deviceId.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: isLight ? Colors.white : const Color(0xFF0F172A),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.fingerprint_rounded, size: 16, color: Color(0xFF0284C7)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Device ID: $_deviceId',
                                              style: const TextStyle(fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () {
                                              Clipboard.setData(ClipboardData(text: _deviceId));
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text(isAm ? 'የመሳሪያ መለያ ቁጥር ተቀድቷል!' : 'Device ID copied!'),
                                                  behavior: SnackBarBehavior.floating,
                                                  duration: const Duration(seconds: 2),
                                                ),
                                              );
                                            },
                                            child: const Padding(
                                              padding: EdgeInsets.all(4.0),
                                              child: Icon(Icons.copy_rounded, size: 16, color: Color(0xFF0284C7)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
