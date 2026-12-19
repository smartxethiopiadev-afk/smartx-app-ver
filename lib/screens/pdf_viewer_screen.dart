import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import '../main.dart';
import '../services/content_support_service.dart';
import '../services/credential_auth_service.dart';
import '../services/hugging_face_service.dart';
import '../services/offline_manager.dart';
import '../services/session_guard.dart';
import '../services/screen_security_service.dart';
import '../services/subscription_service.dart';
import '../widgets/locked_unit_paywall_dialog.dart';
import 'feedback_report_screen.dart';

enum _PdfErrorType {
  none,
  noInternet,
  lockedOrExpired,
  comingSoon,
  loadFailed,
}

/// Ultra High-Definition Full-Screen In-App PDF Viewer Screen
/// - Uses cached links from `learning_contents` (zero repeated DB calls)
/// - Streams/downloads Hugging Face Private Dataset PDFs with Bearer Token + DIRECT proxy bypass
/// - Enforces Unit 2+ expiry lock without deleting local files
/// - Shows clean, non-technical Friendly Errors for every failure state
class PdfViewerScreen extends StatefulWidget {
  final String pdfUrl;
  final String title;
  final String? subject;
  final int? grade;
  final int? unitNumber;
  final String? localFilePath;

  const PdfViewerScreen({
    super.key,
    required this.pdfUrl,
    required this.title,
    this.subject,
    this.grade,
    this.unitNumber,
    this.localFilePath,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen>
    with SingleTickerProviderStateMixin {
  String? _localPath;
  String _effectivePdfUrl = '';
  bool _isLoading = true;
  _PdfErrorType _errorType = _PdfErrorType.none;
  String _friendlyErrorTitle = '';
  String _friendlyErrorMessage = '';

  int _totalPages = 0;
  int _currentPage = 0;
  bool _isReady = false;
  bool _isNightMode = false;
  bool _nightModeExplicitlySet = false;
  bool _isSavingOffline = false;
  bool _isDownloaded = false;
  bool _showControls = true;

  final PdfViewerController _pdfViewerController = PdfViewerController();

@override
  void initState() {
    super.initState();
    ScreenSecurityService.enable();
    _effectivePdfUrl = widget.pdfUrl;
    _checkOfflineStatus();
    _loadPdf();
  }

  @override
  void dispose() {
    ScreenSecurityService.disable();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_nightModeExplicitlySet) {
      _isNightMode = AppStateProvider.of(context).isDarkMode;
    }
  }

  String get _cleanUnitId {
    return OfflineManager
 .buildShortNoteId(
      grade: widget.grade ?? 9,
      subject: widget.subject ?? 'general',
      unit: widget.unitNumber ?? 1,
    );
  }

  bool get _isAm => AppStateProvider.of(context).languageCode == 'am';

  Future<void> _checkOfflineStatus() async {
    final hasOffline = await OfflineManager.hasOfflinePdf(_cleanUnitId);
    if (mounted) {
      setState(() => _isDownloaded = hasOffline);
    }
  }

  void _setFriendlyError(_PdfErrorType type) {
    final isAm = _isAm;
    String title;
    String msg;

    switch (type) {
      case _PdfErrorType.noInternet:
        title = isAm ? 'የኢንተርኔት ግንኙነት የለም' : 'No Internet Connection';
        msg = isAm
            ? 'ይህንን ማስታወሻ ለመክፈት እባክዎ የሞባይል ዳታ ወይም ዋይፋይ (Wi-Fi) ያብሩና እንደገና ይሞክሩ።'
            : 'Please turn on Mobile Data or Wi-Fi to open this short note, then tap Retry.';
        break;
      case _PdfErrorType.lockedOrExpired:
        title = isAm ? 'ፓኬጁ ተቆልፏል / ጊዜው አልቋል' : 'Package Locked or Expired';
        msg = isAm
            ? 'የዚህ ማስታወሻ የአገልግሎት ጊዜ አብቅቷል። ዳግም ማውረድ ሳያስፈልግዎ ፓኬጅዎን ሲያድሱ ወዲያውኑ ይከፈታል።'
            : 'Your access to this short note has expired. Your saved file is safe — renew your package to unlock it immediately.';
        break;
      case _PdfErrorType.comingSoon:
        title = isAm ? 'ማስታወሻው በቅርቡ ይጫናል' : 'Short Note Coming Soon';
        msg = isAm
            ? 'ለዚህ ምዕራፍ የተዘጋጀው አጭር ማስታወሻ በቅርቡ ይጫናል። ትንሽ ቆይተው እንደገና ይሞክሩ!'
            : 'The short note for this unit is being prepared and will be published soon.';
        break;
      case _PdfErrorType.loadFailed:
        title = isAm ? 'ማስታወሻውን መክፈት አልተቻለም' : 'Unable to Open Short Note';
        msg = isAm
            ? 'ማስታወሻውን በማምጣት ላይ ችግር አጋጥሟል። እባክዎ የኢንተርኔት ግንኙነትዎን አረጋግጠው እንደገና ይሞክሩ።'
            : 'Something went wrong while loading this PDF. Please check your connection and try again.';
        break;
      case _PdfErrorType.none:
        title = '';
        msg = '';
        break;
    }

    if (mounted) {
      setState(() {
        _isLoading = false;
        _errorType = type;
        _friendlyErrorTitle = title;
        _friendlyErrorMessage = msg;
      });
    }
  }

  Future<String?> _fetchHuggingFacePdfToTemp(String url) async {
    if (kIsWeb) return null;
    final tempDir = await getTemporaryDirectory();
    final safeId = _cleanUnitId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final tempFile = File('${tempDir.path}/hf_preview_$safeId.pdf');

    final client = HuggingFaceService.createClient(
      connectionTimeout: const Duration(seconds: 30),
    );
    try {
      final req = http.Request('GET', Uri.parse(url));
      HuggingFaceService.applyHeaders(req);
      final resp = await client.send(req).timeout(const Duration(seconds: 50));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final sink = tempFile.openWrite();
        int written = 0;
        try {
          await for (final chunk in resp.stream) {
            sink.add(chunk);
            written += chunk.length;
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
        if (written > 0) {
          return tempFile.path;
        }
      }
      return null;
    } finally {
      client.close();
    }
  }
  Future<void> _loadPdf() async {
    setState(() {
      _isLoading = true;
      _errorType = _PdfErrorType.none;
      _friendlyErrorTitle = '';
      _friendlyErrorMessage = '';
    });

  
  
  try {
      final int unitNum = widget.unitNumber ?? 1;
      final int gradeNum = widget.grade ?? 9;

      // 1. Validate active session (only when authenticated)
      if (await CredentialAuthService.isAuthenticated()) {
        if (!mounted) {
          return;
        }
        final sessionOk =
            await SessionGuard.verifySessionBeforeAccess(context: context);
        if (!sessionOk) {
          _setFriendlyError(_PdfErrorType.lockedOrExpired);
          return;
        }
      } 


      // 2. Enforce Unit 2+ access & expiry lock (without deleting saved file!)
      if (unitNum > 1) {
        final allowed = await SubscriptionService.isPdfUnitAccessible(
          gradeNum,
          unitNum,
          subject: widget.subject,
        );
        if (!allowed) {
          _setFriendlyError(_PdfErrorType.lockedOrExpired);
          return;
        }
      }

      // 3. Check explicit local file path passed from Downloads Hub
      if (widget.localFilePath != null && widget.localFilePath!.isNotEmpty) {
        final file = File(widget.localFilePath!);
        if (await file.exists()) {
          if (mounted) {
            setState(() {
              _localPath = file.path;
              _isDownloaded = true;
              _isLoading = false;
            });
          }
          return;
        }
      }

      // 4. Check protected offline storage
      final offlineModel = await OfflineManager.getOfflinePdfModel(_cleanUnitId);
      if (offlineModel != null && offlineModel.localPath.isNotEmpty) {
        final cachedFile = File(offlineModel.localPath);
        if (await cachedFile.exists()) {
          if (mounted) {
            setState(() {
              _localPath = cachedFile.path;
              _isDownloaded = true;
              _isLoading = false;
            });
          }
          return;
        }
      }

      // 5. Resolve Hugging Face / PDF link from ShortNoteService (uses cached link first)
      String url = _effectivePdfUrl.trim();
      if (url.isEmpty &&
          widget.grade != null &&
          widget.subject != null &&
          widget.unitNumber != null) {
        final fetched = await ShortNoteService.getPdfUrl(
          grade: widget.grade!,
          subject: widget.subject!,
          unitNumber: widget.unitNumber!,
        );
        if (fetched != null && fetched.isNotEmpty) {
          url = fetched.trim();
          _effectivePdfUrl = url;
        }
      }

      if (url.isEmpty) {
        final bool hasNet = await OfflineManager.isNetworkAvailable();
        _setFriendlyError(
          hasNet ? _PdfErrorType.comingSoon : _PdfErrorType.noInternet,
        );
        return;
      }

      final bool hasNet = await OfflineManager.isNetworkAvailable();
      if (!hasNet) {
        _setFriendlyError(_PdfErrorType.noInternet);
        return;
      }

      final resolvedUrl = OfflineManager.resolveDirectMediaUrl(url);
      _effectivePdfUrl = resolvedUrl;

      // 6. Stream Hugging Face Private PDF safely via Bearer Token + Proxy Bypass
      if (!kIsWeb && HuggingFaceService.isHuggingFaceUrl(resolvedUrl)) {
        final localPreview = await _fetchHuggingFacePdfToTemp(resolvedUrl);
        if (localPreview != null && mounted) {
          setState(() {
            _localPath = localPreview;
            _isLoading = false;
          });
          return;
        } else {
          _setFriendlyError(_PdfErrorType.loadFailed);
          return;
        }
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[PdfViewerScreen] Load PDF notice: $e');
      final hasNet = await OfflineManager.isNetworkAvailable();
      _setFriendlyError(
        hasNet ? _PdfErrorType.loadFailed : _PdfErrorType.noInternet,
      );
    }
  }

  Future<void> _saveToDownloads() async {
    if (_isSavingOffline || _effectivePdfUrl.isEmpty) return;
    final bool isAm = _isAm;

    final hasNet = await OfflineManager.isNetworkAvailable();
    if (!hasNet) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm
                ? 'ለማውረድ እባክዎ መጀመሪያ ኢንተርኔት (ዳታ/Wi-Fi) ያብሩ።'
                : 'Please turn on Mobile Data or Wi-Fi to save offline.',
            style: GoogleFonts.notoSansEthiopic(fontWeight: FontWeight.w700),
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSavingOffline = true);

    try {
      await OfflineManager.downloadAndSavePdfFile(
        unitId: _cleanUnitId,
        pdfUrl: _effectivePdfUrl,
        title: widget.title,
        subject: widget.subject,
        grade: widget.grade,
        unit: widget.unitNumber,
      );

      if (mounted) {
        setState(() {
          _isSavingOffline = false;
          _isDownloaded = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded,
                    color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isAm
                        ? 'ማስታወሻው ከመስመር ውጭ በተሳካ ሁኔታ ተቀምጧል!'
                        : 'Saved to Downloads Hub! (Available Offline)',
                    style:
                        GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('[PdfViewerScreen] Save offline notice: $e');
      if (mounted) {
        setState(() => _isSavingOffline = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isAm
                  ? 'ማስታወሻውን ማውረድ አልተቻለም። እባክዎ ኢንተርኔትዎን አረጋግጠው እንደገና ይሞክሩ።'
                  : 'Could not save offline. Please check your connection and retry.',
              style: GoogleFonts.notoSansEthiopic(fontWeight: FontWeight.w700),
            ),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
  }

  void _jumpToPageDialog() {
    if (_totalPages <= 1) return;
    final controller = TextEditingController(text: '${_currentPage + 1}');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            const Icon(Icons.menu_book_rounded,
                color: Color(0xFF0284C7), size: 22),
            const SizedBox(width: 8),
            Text(
              'ወደ ገጽ ሂድ (Jump to Page)',
              style: GoogleFonts.notoSansEthiopic(
                  fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ],
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Page (1 - $_totalPages)',
            hintText: 'e.g. 5',
            prefixIcon: const Icon(Icons.numbers_rounded),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel',
                style:
                    GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            onPressed: () {
              final val = int.tryParse(controller.text.trim());
              if (val != null && val >= 1 && val <= _totalPages) {
                _pdfViewerController.goToPage(pageNumber: val);
                Navigator.of(ctx).pop();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Go'),
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final appConfig = AppStateProvider.of(context);
    final isDark = appConfig.isDarkMode;

    final Color bgColor = _isNightMode
        ? const Color(0xFF0F172A)
        : (isDark ? const Color(0xFF121212) : const Color(0xFFF1F5F9));
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subTextColor =
        isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: bgColor,
      extendBodyBehindAppBar: true,
      body: SafeArea(
        top: false,
        bottom: false,
        child: _buildBody(bgColor, textColor, subTextColor),
      ),
    );
  }

  Widget _buildBody(Color bgColor, Color textColor, Color subTextColor) {
    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0284C7)),
            ),
            const SizedBox(height: 20),
            Text(
              _isAm ? 'ማስታወሻውን በመክፈት ላይ...' : 'Opening Short Note PDF...',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _isAm
                  ? 'ጥራት ያለው ፒዲኤፍ እየተዘጋጀ ነው'
                  : 'High-resolution rendering in progress',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                color: subTextColor,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorType != _PdfErrorType.none) {
      return _buildFriendlyErrorView(textColor, subTextColor);
    }

    if (kIsWeb) {
      return _buildWebView(textColor, subTextColor);
    }

    if (_localPath == null && _effectivePdfUrl.isEmpty) {
      return const SizedBox.shrink();
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _toggleControls,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              padding: EdgeInsets.only(
                top: _showControls
                    ? (MediaQuery.of(context).padding.top + 82)
                    : (MediaQuery.of(context).padding.top + 10),
                bottom: _showControls
                    ? (MediaQuery.of(context).padding.bottom + 82)
                    : MediaQuery.of(context).padding.bottom,
              ),
              child: ColorFiltered(
                colorFilter: _isNightMode
                    ? const ColorFilter.matrix(<double>[
                        -1, 0, 0, 0, 255,
                        0, -1, 0, 0, 255,
                        0, 0, -1, 0, 255,
                        0, 0, 0, 1, 0,
                      ])
                    : const ColorFilter.mode(
                        Colors.transparent, BlendMode.dst),
                child: _localPath != null
                    ? PdfViewer.file(
                        _localPath!,
                        controller: _pdfViewerController,
                        params: PdfViewerParams(
                          onDocumentChanged: (document) {
                            if (document != null && mounted) {
                              setState(() {
                                _totalPages = document.pages.length;
                                _isReady = true;
                              });
                            }
                          },
                          onPageChanged: (pageNumber) {
                            if (pageNumber != null && mounted) {
                              setState(() => _currentPage = pageNumber - 1);
                            }
                          },
                        ),
                      )
                    : PdfViewer.uri(
                        Uri.parse(_effectivePdfUrl),
                        controller: _pdfViewerController,
                        params: PdfViewerParams(
                          onDocumentChanged: (document) {
                            if (document != null && mounted) {
                              setState(() {
                                _totalPages = document.pages.length;
                                _isReady = true;
                              });
                            }
                          },
                          onPageChanged: (pageNumber) {
                            if (pageNumber != null && mounted) {
                              setState(() => _currentPage = pageNumber - 1);
                            }
                          },
                        ),
                      ),
              ),
            ),
          ),
          if (!_isReady)
            Container(
              color: bgColor,
              child: const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0284C7)),
                ),
              ),
            ),
          if (!_showControls && _isReady && _totalPages > 0)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              right: 16,
              child: GestureDetector(
                onTap: _toggleControls,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.touch_app_rounded,
                          color: Colors.white, size: 13),
                      const SizedBox(width: 4),
                      Text(
                        '${_currentPage + 1} / $_totalPages',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_showControls && _isReady && _totalPages > 1) ...[
            Positioned(
              left: 12,
              top: 0,
              bottom: 0,
              child: Center(
                child: AnimatedOpacity(
                  opacity: _currentPage > 0 ? 1.0 : 0.3,
                  duration: const Duration(milliseconds: 200),
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.65),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _currentPage > 0
                          ? () => _pdfViewerController.goToPage(
                              pageNumber: _currentPage)
                          : null,
                      child: const Padding(
                        padding: EdgeInsets.all(10.0),
                        child: Icon(Icons.chevron_left_rounded,
                            color: Colors.white, size: 28),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 0,
              bottom: 0,
              child: Center(
                child: AnimatedOpacity(
                  opacity: _currentPage < _totalPages - 1 ? 1.0 : 0.3,
                  duration: const Duration(milliseconds: 200),
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.65),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _currentPage < _totalPages - 1
                          ? () => _pdfViewerController.goToPage(
                              pageNumber: _currentPage + 2)
                          : null,
                      child: const Padding(
                        padding: EdgeInsets.all(10.0),
                        child: Icon(Icons.chevron_right_rounded,
                            color: Colors.white, size: 28),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          AnimatedPositioned(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            top: _showControls ? 0 : -130,
            left: 0,
            right: 0,
            child: _buildFloatingTopBar(),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            bottom: _showControls ? 0 : -130,
            left: 0,
            right: 0,
            child: _buildFloatingBottomToolbar(),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingTopBar() {
    final topPadding = MediaQuery.of(context).padding.top;

    return Container(
      padding: EdgeInsets.fromLTRB(12, topPadding + 12, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.96),
        border: const Border(
          bottom: BorderSide(color: Color(0xFF334155), width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
            tooltip: 'Go Back',
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                if (widget.subject != null && widget.subject!.isNotEmpty)
                  Text(
                    '${widget.subject!} • Grade ${widget.grade ?? ""} • Unit ${widget.unitNumber ?? ""}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF38BDF8),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Zoom In',
            icon: const Icon(Icons.zoom_in_rounded,
                color: Color(0xFF38BDF8), size: 21),
            onPressed: _pdfViewerController.zoomUp,
          ),
          IconButton(
            tooltip:
                _isNightMode ? 'Light Page View' : 'Dark Mode (Eye Comfort)',
            icon: Icon(
              _isNightMode ? Icons.nightlight_round : Icons.wb_sunny_rounded,
              color: _isNightMode
                  ? const Color(0xFFFBBF24)
                  : const Color(0xFF94A3B8),
              size: 21,
            ),
            onPressed: () {
              setState(() {
                _nightModeExplicitlySet = true;
                _isNightMode = !_isNightMode;
              });
            },
          ),
          IconButton(
            tooltip: _isDownloaded ? 'Downloaded (Offline)' : 'Download PDF',
            icon: _isSavingOffline
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Color(0xFF38BDF8)),
                    ),
                  )
                : Icon(
                    _isDownloaded
                        ? Icons.cloud_done_rounded
                        : Icons.download_rounded,
                    color:
                        _isDownloaded ? const Color(0xFF10B981) : Colors.white,
                    size: 21,
                  ),
            onPressed: () async {
              if (!_isDownloaded) {
                await _saveToDownloads();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingBottomToolbar() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    if (!_isReady || _totalPages <= 0) return const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, bottomPadding + 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.96),
        border: const Border(
          top: BorderSide(color: Color(0xFF334155), width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          ElevatedButton.icon(
            onPressed: _currentPage > 0
                ? () => _pdfViewerController.goToPage(pageNumber: _currentPage)
                : null,
            icon: const Icon(Icons.chevron_left_rounded, size: 20),
            label: Text(
              'Prev',
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
          GestureDetector(
            onTap: _jumpToPageDialog,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.menu_book_rounded,
                      size: 16, color: Color(0xFF0284C7)),
                  const SizedBox(width: 6),
                  Text(
                    'Page ${_currentPage + 1} of $_totalPages',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0284C7),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit_rounded,
                      size: 14, color: Color(0xFF0284C7)),
                ],
              ),
            ),
          ),
          ElevatedButton(
            onPressed: _currentPage < _totalPages - 1
                ? () =>
                    _pdfViewerController.goToPage(pageNumber: _currentPage + 2)
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Next',
                  style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800, fontSize: 12.5),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebView(Color textColor, Color subTextColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.picture_as_pdf_rounded,
                size: 64, color: Color(0xFF0284C7)),
            const SizedBox(height: 16),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'PDF viewer is loading the document in-app.',
              textAlign: TextAlign.center,
              style:
                  GoogleFonts.plusJakartaSans(fontSize: 13, color: subTextColor),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadPdf,
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              label: Text(
                'እንደገና ይሞክሩ (Retry)',
                style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0284C7),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFriendlyErrorView(Color textColor, Color subTextColor) {
    final isAm = _isAm;
    final isLight = !AppStateProvider.of(context).isDarkMode;
    final unitLabel =
        'Grade ${widget.grade ?? ""} • ${widget.subject ?? ""} • Unit ${widget.unitNumber ?? ""}';

    final bool isLocked = _errorType == _PdfErrorType.lockedOrExpired;
    final bool isOffline = _errorType == _PdfErrorType.noInternet;
    final Color accentColor = isLocked
        ? const Color(0xFFF59E0B)
        : (isOffline ? const Color(0xFFEF4444) : const Color(0xFF0284C7));
    final IconData iconData = isLocked
        ? Icons.lock_clock_rounded
        : (isOffline ? Icons.wifi_off_rounded : Icons.menu_book_rounded);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.all(28.0),
          decoration: BoxDecoration(
            color: isLight ? Colors.white : const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color:
                  isLight ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isLight ? 0.04 : 0.2),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(iconData, size: 44, color: accentColor),
              ),
              const SizedBox(height: 18),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isOffline ? (isAm ? 'ግንኙነት የለም' : 'Offline') : unitLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _friendlyErrorTitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.notoSansEthiopic(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _friendlyErrorMessage,
                textAlign: TextAlign.center,
                style: GoogleFonts.notoSansEthiopic(
                  fontSize: 13.5,
                  height: 1.5,
                  color: subTextColor,
                ),
              ),
              const SizedBox(height: 24),
              if (isLocked)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      LockedUnitPaywallDialog.show(
                        context,
                        grade: widget.grade ?? 9,
                        subject: widget.subject ?? 'General',
                        unitNumber: widget.unitNumber ?? 1,
                        isDarkMode: !isLight,
                        languageCode: isAm ? 'am' : 'en',
                        onUnlocked: _loadPdf,
                      );
                    },
                    icon: const Icon(Icons.lock_open_rounded, size: 18),
                    label: Text(
                      isAm ? 'ፓኬጅ ክፈት / አድስ' : 'Unlock / Renew Package',
                      style: GoogleFonts.notoSansEthiopic(
                          fontWeight: FontWeight.w800),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                  ),
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: Text(
                        isAm ? 'ተመለስ' : 'Go Back',
                        style: GoogleFonts.notoSansEthiopic(
                            fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: _loadPdf,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(
                        isAm ? 'እንደገና ሞክር' : 'Retry',
                        style: GoogleFonts.notoSansEthiopic(
                            fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        elevation: 0,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 14),
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FeedbackReportScreen(
                        isDarkMode: !isLight,
                        languageCode: isAm ? 'am' : 'en',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.support_agent_rounded,
                    size: 18, color: Color(0xFF0284C7)),
                label: Text(
                  isAm ? 'አድሚኑን ያግኙ (Contact Admin)' : 'Contact Admin',
                  style: GoogleFonts.notoSansEthiopic(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0284C7),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}