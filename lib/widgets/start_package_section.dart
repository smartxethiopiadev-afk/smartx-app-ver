import 'package:material_ui/material_ui.dart';
import '../services/subscription_service.dart';

/// Approved-but-not-started packages, running packages and receipt upload,
/// shown together at the top of the Payment & Packages page.
class StartPackageSection extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final String Function(String packageId) packageLabel;
  final VoidCallback onUploadReceipt;
  final VoidCallback onChanged;

  const StartPackageSection({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.packageLabel,
    required this.onUploadReceipt,
    required this.onChanged,
  });

  @override
  State<StartPackageSection> createState() => _StartPackageSectionState();
}

class _StartPackageSectionState extends State<StartPackageSection> {
  static const Color _green = Color(0xFF10B981);
  static const Color _blue = Color(0xFF2563EB);

  String? _startingId;

  bool get _isAm => widget.languageCode == 'am';

  String? _durationText(String packageId) {
    final mins = SubscriptionService.getPendingDurationMinutesSync(packageId);
    if (mins == null || mins <= 0) return null;
    return SubscriptionService.formatDurationMinutes(mins,
        languageCode: widget.languageCode);
  }

  /// The countdown cannot be paused or undone, so ask first.
  Future<void> _confirmAndStart(String packageId) async {
    if (_startingId != null) return;
    final duration = _durationText(packageId);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_isAm ? 'ፓኬጁን አሁን ይጀምሩ?' : 'Start this package now?'),
        content: Text(
          '${widget.packageLabel(packageId)}\n'
          '${duration == null ? '' : '${_isAm ? 'ቆይታ' : 'Duration'}: $duration\n'}\n'
          '${_isAm ? 'ሰዓቱ አንዴ ከጀመረ ማቆም አይቻልም።' : 'Once the timer starts it cannot be paused.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_isAm ? 'በኋላ' : 'Not yet'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_isAm ? 'አሁን ጀምር' : 'Start now'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _startingId = packageId);
    final res = await SubscriptionService.activateReadyPackage(
      packageId,
      languageCode: widget.languageCode,
    );
    if (!mounted) return;
    setState(() => _startingId = null);
    widget.onChanged();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? _green : const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white;
    final textColor =
        widget.isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final subColor = widget.isDarkMode
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    final pending = SubscriptionService.getPendingPackagesSync().keys.toList();
    // Expired packages are not listed as active.
    final active = SubscriptionService.getUnlockedPackagesSync()
        .where(SubscriptionService.isPackageActiveSync)
        .toList()
      ..sort();

    BoxDecoration box(Color accent) => BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: 0.5), width: 1.4),
        );

    Text title(String text, Color color) => Text(
          text,
          style: TextStyle(
              fontSize: 14, fontWeight: FontWeight.w900, color: color),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final id in pending)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: box(_green),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title(
                    _isAm
                        ? '🎉 ክፍያዎ ጸድቋል — ለመጀመር ዝግጁ'
                        : '🎉 Payment approved — ready to start',
                    _green),
                const SizedBox(height: 8),
                title(widget.packageLabel(id), textColor),
                if (_durationText(id) != null)
                  Text(
                    '${_isAm ? 'ቆይታ' : 'Duration'}: ${_durationText(id)}',
                    style: TextStyle(fontSize: 12, color: subColor),
                  ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed:
                      _startingId != null ? null : () => _confirmAndStart(id),
                  icon: _startingId == id
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.rocket_launch_rounded, size: 18),
                  label: Text(_startingId == id
                      ? (_isAm ? 'በመጀመር ላይ...' : 'Starting...')
                      : (_isAm ? 'ፓኬጅዎን ያስጀምሩ' : 'Start Your Package')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _green,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: box(active.isEmpty ? _blue : _green),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title(
                  active.isNotEmpty
                      ? (_isAm ? 'ንቁ ፓኬጆችዎ' : 'Your active packages')
                      : (_isAm ? 'ንቁ ፓኬጅ የለዎትም' : 'No active package'),
                  textColor),
              const SizedBox(height: 8),
              if (active.isEmpty)
                Text(
                  pending.isNotEmpty
                      ? (_isAm
                          ? 'ከላይ ያለውን ፓኬጅ ያስጀምሩ።'
                          : 'Start your approved package above.')
                      : (_isAm
                          ? 'ደረሰኝ ይላኩ፤ ሲጸድቅ የማስጀመሪያ ቁልፍ እዚህ ይወጣል።'
                          : 'Upload a receipt. Once approved, the Start button appears here.'),
                  style: TextStyle(fontSize: 12, color: subColor, height: 1.4),
                ),
              for (final id in active)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_rounded,
                          color: _green, size: 17),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.packageLabel(id),
                          style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: textColor),
                        ),
                      ),
                      Text(
                        SubscriptionService.formatPackageRemainingTimeSync(id,
                            languageCode: widget.languageCode),
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: _green),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: widget.onUploadReceipt,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: Text(_isAm ? 'የክፍያ ደረሰኝ ላክ' : 'Upload payment receipt'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blue,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(46),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
