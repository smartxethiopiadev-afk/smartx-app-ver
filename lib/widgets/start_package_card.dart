import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../services/subscription_service.dart';

/// One card for the whole payment flow: active packages, "Start" for approved
/// ones and receipt upload. No countdown: an expired package simply disappears.
class StartPackageCard extends StatefulWidget {
  final String languageCode;
  final bool isDarkMode;
  final VoidCallback? onStarted;
  final VoidCallback? onUpload;
  const StartPackageCard(
      {super.key,
      required this.languageCode,
      this.isDarkMode = false,
      this.onStarted,
      this.onUpload});

  @override
  State<StartPackageCard> createState() => _StartPackageCardState();
}

class _StartPackageCardState extends State<StartPackageCard> {
  String? _busy;

  @override
  void initState() {
    super.initState();
    SubscriptionService.addListener(_refresh);
    SubscriptionService.init().then((_) => _refresh());
  }

  @override
  void dispose() {
    SubscriptionService.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String _t(String en, String am) => widget.languageCode == 'am' ? am : en;

  String _title(String id) =>
      id.replaceFirst('pkg_', '').replaceAll('_', ' ').toUpperCase();

  Future<void> _start(String id) async {
    if (_busy != null) return;
    setState(() => _busy = id);
    try {
      // Starting cannot be undone, so ask first.
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(_title(id)),
          content: Text(_t(
              'Start this package now? Its duration begins immediately and cannot be paused.',
              'ይህን ፓኬጅ አሁን ይጀምሩ? ጊዜው ወዲያውኑ ይጀምራል፣ ማቆምም አይቻልም።')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(_t('Later', 'በኋላ'))),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(_t('Start', 'ጀምር'))),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      final res = await SubscriptionService.activateReadyPackage(id,
          languageCode: widget.languageCode);
      if (!mounted) return;
      widget.onStarted?.call();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.message)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(_t('Something went wrong. Please try again.',
                'ችግር ተፈጥሯል። እባክዎ እንደገና ይሞክሩ።'))));
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Widget _row(String id, {required bool ready}) {
    final dark = widget.isDarkMode;
    const green = Color(0xFF059669);
    const amber = Color(0xFFD97706);
    final color = ready ? amber : green;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.18 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(ready ? Icons.card_giftcard_rounded : Icons.verified_rounded,
              color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(_title(id),
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: dark ? Colors.white : const Color(0xFF0F172A))),
          ),
          const SizedBox(width: 8),
          if (ready)
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: green, foregroundColor: Colors.white),
              onPressed: _busy == null ? () => _start(id) : null,
              child: _busy == id
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_t('Start', 'ጀምር')),
            )
          else
            Text(_t('Active', 'ንቁ'),
                style: const TextStyle(
                    color: green, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.isDarkMode;
    final pending = SubscriptionService.getPendingPackagesSync().keys.toList();
    final active = SubscriptionService.getUnlockedPackagesSync().toList()
      ..sort();
    final muted = dark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
            color: dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x140D2353), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_rounded,
                  color: Color(0xFFF59E0B), size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_t('My Packages', 'የእኔ ፓኬጆች'),
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: dark ? Colors.white : const Color(0xFF0D2353))),
              ),
            ],
          ),
          for (final id in pending) _row(id, ready: true),
          for (final id in active)
            if (!pending.contains(id)) _row(id, ready: false),
          if (pending.isEmpty && active.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                  _t('Pay, upload your receipt, then tap Start here once it is approved.',
                      'ከፍለው ደረሰኝ ይላኩ፤ ሲጸድቅ እዚህ "ጀምር" የሚለውን ይጫኑ።'),
                  style: TextStyle(color: muted, height: 1.4)),
            ),
          if (widget.onUpload != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0D2353),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: widget.onUpload,
                icon: const Icon(Icons.upload_file_rounded),
                label: Text(_t('Upload payment receipt', 'የክፍያ ደረሰኝ ላክ')),
              ),
            ),
        ],
      ),
    );
  }
}
