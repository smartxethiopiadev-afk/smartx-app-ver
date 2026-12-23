import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../services/subscription_service.dart';

/// Start Your Package button, live countdown and expiry date.
/// Used by the Payment & Packages page and, with [readyOnly], by the
/// receipt upload box.
class StartPackageSection extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final bool readyOnly;
  final VoidCallback? onUploadReceipt;
  final VoidCallback? onChanged;

  const StartPackageSection({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    this.readyOnly = false,
    this.onUploadReceipt,
    this.onChanged,
  });

  static String packageTitle(String id, bool isAm) {
    if (id == 'pkg_all_grades') {
      return isAm ? 'VIP ሁሉም ክፍሎች (9–12)' : 'VIP All Grades (9–12)';
    }
    if (id.startsWith('pkg_exam_12')) {
      final stream = id.endsWith('_natural')
          ? ' (Natural)'
          : id.endsWith('_social')
              ? ' (Social)'
              : '';
      return (isAm ? '12ኛ ክፍል ኢንትራንስ' : 'Grade 12 Exam Mode') + stream;
    }
    if (id.endsWith('_note')) {
      return isAm ? 'የShort Note ፓኬጅ' : 'Short Notes Pack';
    }
    if (id.endsWith('_quiz')) {
      return isAm ? 'የQuiz እና ፈተና ፓኬጅ' : 'Quiz & Practice Pack';
    }
    final grade = RegExp(r'^pkg_grade_(\d+)$').firstMatch(id)?.group(1);
    if (grade != null) {
      return isAm ? '$gradeኛ ክፍል ሙሉ ፓኬጅ' : 'Grade $grade Full Pack';
    }
    return id;
  }

  @override
  State<StartPackageSection> createState() => _StartPackageSectionState();
}

class _StartPackageSectionState extends State<StartPackageSection> {
  static const Color _green = Color(0xFF10B981);
  static const Color _blue = Color(0xFF2563EB);
  static const Color _amber = Color(0xFFF59E0B);
  static const Color _red = Color(0xFFEF4444);

  String? _startingId;
  Timer? _ticker;

  bool get _isAm => widget.languageCode == 'am';
  String _t(String en, String am) => _isAm ? am : en;

  @override
  void initState() {
    super.initState();
    SubscriptionService.addListener(_refresh);
    SubscriptionService.init().then((_) async {
      _refresh();
      // The upload box has no sync of its own, so fetch new approvals here.
      if (widget.readyOnly) {
        try {
          await SubscriptionService.validateAndSyncWithDatabase();
        } catch (_) {}
        _refresh();
      }
    });
    if (!widget.readyOnly) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    SubscriptionService.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String? _durationText(String id) {
    final mins = SubscriptionService.getPendingDurationMinutesSync(id);
    if (mins == null || mins <= 0) return null;
    return SubscriptionService.formatDurationMinutes(mins,
        languageCode: widget.languageCode);
  }

  Future<void> _confirmAndStart(String id) async {
    if (_startingId != null) return;
    final title = StartPackageSection.packageTitle(id, _isAm);
    final duration = _durationText(id);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.rocket_launch_rounded, color: _green, size: 36),
        title: Text(_t('Start this package now?', 'ፓኬጁን አሁን ይጀምሩ?')),
        content: Text(
          '$title\n'
          '${duration == null ? '' : '${_t('Duration', 'ቆይታ')}: $duration\n'}\n'
          '${_t('Once the timer starts it cannot be paused.', 'ሰዓቱ አንዴ ከጀመረ ማቆም አይቻልም።')}',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(_t('Not yet', 'በኋላ')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_t('Start now', 'አሁን ጀምር')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _startingId = id);
    final res = await SubscriptionService.activateReadyPackage(
      id,
      languageCode: widget.languageCode,
    );
    if (!mounted) return;
    setState(() => _startingId = null);
    widget.onChanged?.call();

    // A dialog, because a snackbar would be hidden behind the upload box.
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          res.success ? Icons.check_circle_rounded : Icons.error_rounded,
          color: res.success ? _green : _red,
          size: 40,
        ),
        content: Text(res.message, textAlign: TextAlign.center),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_t('OK', 'እሺ')),
          ),
        ],
      ),
    );
  }

  Widget _readyCard(String id) {
    final duration = _durationText(id);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF047857), Color(0xFF10B981)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _green.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _t('🎉 Approved and ready to start', '🎉 ጸድቋል፤ ለመጀመር ዝግጁ ነው'),
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            StartPackageSection.packageTitle(id, _isAm),
            style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w900),
          ),
          if (duration != null)
            Text(
              '${_t('Duration', 'ቆይታ')}: $duration',
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
            ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed:
                _startingId != null ? null : () => _confirmAndStart(id),
            icon: _startingId == id
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.rocket_launch_rounded, size: 20),
            label: Text(
              _startingId == id
                  ? _t('Starting...', 'በመጀመር ላይ...')
                  : _t('Start Your Package', 'ፓኬጅዎን ያስጀምሩ'),
              style:
                  const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF047857),
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeBox(int value, String label, Color color) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Text(
                value.toString().padLeft(2, '0'),
                style: TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w900, color: color),
              ),
              FittedBox(
                child: Text(
                  label,
                  style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: color),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _activeCard(String id, Color cardBg, Color textColor, Color subColor) {
    final left = SubscriptionService.getRemainingDurationForPackageSync(id);
    final expiry = SubscriptionService.getPackageExpirySync(id)?.toLocal();
    // Green: plenty of time. Amber: under 3 days. Red: under 1 day.
    final color = left == null || left.inDays >= 3
        ? _green
        : left.inDays >= 1
            ? _amber
            : _red;
    String two(int n) => n.toString().padLeft(2, '0');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.verified_rounded, color: color, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  StartPackageSection.packageTitle(id, _isAm),
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: textColor),
                ),
              ),
            ],
          ),
          if (left != null) ...[
            const SizedBox(height: 12),
            Text(_t('Time remaining', 'የቀረዎት ጊዜ'),
                style: TextStyle(fontSize: 12, color: subColor)),
            const SizedBox(height: 6),
            Row(
              children: [
                _timeBox(left.inDays, _t('Days', 'ቀን'), color),
                _timeBox(left.inHours % 24, _t('Hours', 'ሰዓት'), color),
                _timeBox(left.inMinutes % 60, _t('Mins', 'ደቂቃ'), color),
                _timeBox(left.inSeconds % 60, _t('Secs', 'ሰከንድ'), color),
              ],
            ),
          ],
          if (expiry != null) ...[
            const SizedBox(height: 10),
            Text(
              '${_t('Ends on', 'የሚያበቃው')}: ${expiry.year}-${two(expiry.month)}-${two(expiry.day)}  ${two(expiry.hour)}:${two(expiry.minute)}',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: subColor),
            ),
          ],
        ],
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

    if (widget.readyOnly) {
      if (pending.isEmpty) return const SizedBox.shrink();
      return ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 220),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Column(children: [for (final id in pending) _readyCard(id)]),
        ),
      );
    }

    final active = SubscriptionService.getUnlockedPackagesSync()
        .where(SubscriptionService.isPackageActiveSync)
        .toList()
      ..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final id in pending) _readyCard(id),
        for (final id in active) _activeCard(id, cardBg, textColor, subColor),
        if (pending.isEmpty && active.isEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _blue.withValues(alpha: 0.35)),
            ),
            child: Column(
              children: [
                const Icon(Icons.lock_clock_rounded, color: _blue, size: 40),
                const SizedBox(height: 8),
                Text(
                  _t('No active package', 'ንቁ ፓኬጅ የለዎትም'),
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: textColor),
                ),
                const SizedBox(height: 8),
                Text(
                  _t(
                    '1. Upload your receipt\n2. Wait for approval (3–12 hours)\n3. Tap Start Your Package',
                    '1. ደረሰኝዎን ይላኩ\n2. እስኪጸድቅ ይጠብቁ (ከ3–12 ሰዓት)\n3. "ፓኬጅዎን ያስጀምሩ" ይንኩ',
                  ),
                  style: TextStyle(fontSize: 12.5, height: 1.7, color: subColor),
                ),
              ],
            ),
          ),
        ElevatedButton.icon(
          onPressed: widget.onUploadReceipt,
          icon: const Icon(Icons.upload_file_rounded, size: 19),
          label: Text(_t('Upload payment receipt', 'የክፍያ ደረሰኝ ላክ')),
          style: ElevatedButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }
}
