import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/video_model.dart';
import '../services/download_service.dart';
import '../services/video_compression_service.dart';

/// Bottom sheet: the student sees the MB size of every quality and chooses
/// BEFORE the download starts. Returns the chosen [DownloadQuality] or null.
class VideoDownloadSheet {
  static Future<DownloadQuality?> pick(
    BuildContext context, {
    required VideoModel video,
    required bool isDarkMode,
    required bool isAmharic,
  }) {
    return showModalBottomSheet<DownloadQuality>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _Sheet(
        video: video,
        isDark: isDarkMode,
        am: isAmharic,
      ),
    );
  }
}

class _Sheet extends StatefulWidget {
  final VideoModel video;
  final bool isDark;
  final bool am;
  const _Sheet({required this.video, required this.isDark, required this.am});

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  int? _bytes;
  bool _loading = true;
  double? _bps;
  bool _testing = true;
  DownloadQuality _selected = DownloadQuality.original;

  @override
  void initState() {
    super.initState();
    _loadSize();
    _testSpeed();
  }

  Future<void> _testSpeed() async {
    final bps = await DownloadService.measureSpeed(widget.video);
    if (!mounted) return;
    setState(() {
      _bps = bps;
      _testing = false;
    });
  }

  /// Estimated time. Every choice downloads the full file first.
  String _eta() {
    if (_bytes == null || _bps == null) return '';
    final sec = (_bytes! / _bps!).ceil();
    if (sec < 60) return widget.am ? '$sec ሰከንድ' : '$sec sec';
    final min = (sec / 60).ceil();
    return widget.am ? '$min ደቂቃ' : '$min min';
  }

  Future<void> _loadSize() async {
    final b = await DownloadService.fetchVideoSizeBytes(widget.video);
    if (!mounted) return;
    setState(() {
      _bytes = b;
      _loading = false;
    });
  }

  String _mb(DownloadQuality q) {
    if (_bytes == null) return '—';
    final mb = (_bytes! * q.sizeFactor) / (1024 * 1024);
    final text = mb >= 100 ? mb.toStringAsFixed(0) : mb.toStringAsFixed(1);
    return q == DownloadQuality.original ? '$text MB' : '≈ $text MB';
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = widget.isDark;
    final bool am = widget.am;
    final Color bg = dark ? const Color(0xFF1E293B) : Colors.white;
    final Color text = dark ? Colors.white : const Color(0xFF0F172A);
    final Color sub = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    const Color accent = Color(0xFF2563EB);

    final options = VideoCompressionService.isSupported
        ? DownloadQuality.values
        : const [DownloadQuality.original];

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: sub.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              am ? 'ቪዲዮውን አውርድ' : 'Download video',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 19, fontWeight: FontWeight.w900, color: text),
            ),
            const SizedBox(height: 4),
            Text(
              widget.video.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: sub),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.speed_rounded, size: 17, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _testing
                        ? (am ? 'ፍጥነት በመለካት ላይ...' : 'Testing speed...')
                        : _bps == null
                            ? (am ? 'ፍጥነት አልታወቀም' : 'Speed unavailable')
                            : '${am ? 'ፍጥነት' : 'Speed'}: '
                                '${DownloadService.formatSpeed(_bps!)}'
                                '${_eta().isEmpty ? '' : '  •  ≈ ${_eta()}'}',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
              )
            else
              ...options.map((q) {
                final sel = _selected == q;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _selected = q),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        color: sel
                            ? accent.withValues(alpha: dark ? 0.2 : 0.07)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: sel
                              ? accent
                              : (dark
                                  ? const Color(0xFF334155)
                                  : const Color(0xFFE2E8F0)),
                          width: sel ? 1.6 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(q.iconData, color: accent, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(q.title(am),
                                    style: GoogleFonts.plusJakartaSans(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: text)),
                                const SizedBox(height: 2),
                                Text(q.subtitle(am),
                                    style: TextStyle(
                                        fontSize: 11.5, color: sub)),
                              ],
                            ),
                          ),
                          Text(_mb(q),
                              style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: sel ? accent : text)),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            if (!_loading &&
                _selected != DownloadQuality.original &&
                VideoCompressionService.isSupported)
              Padding(
                padding: const EdgeInsets.only(bottom: 6, top: 2),
                child: Text(
                  am
                      ? 'መጀመሪያ ሙሉው ቪዲዮ ይወርዳል፤ ከዚያ ስልክዎ ይጨምቀዋል። የሚቀንሰው የሚይዘው ቦታ ነው፤ ዳታ አይደለም። መጠኑ ግምት ነው።'
                      : 'The full video downloads first, then your phone shrinks it. This saves storage, not data. Sizes are estimates.',
                  style: TextStyle(fontSize: 11, color: sub),
                ),
              ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                onPressed:
                    _loading ? null : () => Navigator.pop(context, _selected),
                icon: const Icon(Icons.download_rounded,
                    color: Colors.white, size: 20),
                label: Text(
                  am ? 'አውርድ' : 'Download',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
