import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../services/subscription_service.dart';

/// Standalone "Start Your Package" button for approved, not yet started packages.
class StartPackageCard extends StatefulWidget {
  final String languageCode;
  final VoidCallback? onStarted;
  const StartPackageCard({super.key, required this.languageCode, this.onStarted});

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

  Future<void> _start(String id) async {
    setState(() => _busy = id);
    final res = await SubscriptionService.activateReadyPackage(id,
        languageCode: widget.languageCode);
    if (!mounted) return;
    setState(() => _busy = null);
    widget.onStarted?.call();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(res.message)));
  }

  @override
  Widget build(BuildContext context) {
    final am = widget.languageCode == 'am';
    final ids = SubscriptionService.getPendingPackagesSync().keys.toList();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [Color(0xFF047857), Color(0xFF10B981)]),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            am ? '🚀 ፓኬጅዎን ይጀምሩ' : '🚀 Start Your Package',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white),
          ),
          const SizedBox(height: 6),
          if (ids.isEmpty)
            Text(
              am
                  ? 'ደረሰኝዎ ሲጸድቅ የመጀመሪያ ቁልፉ እዚህ ይታያል።'
                  : 'Your start button appears here once your receipt is approved.',
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
            ),
          for (final id in ids)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF047857),
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: _busy == null ? () => _start(id) : null,
                child: Text(_busy == id
                    ? (am ? 'እባክዎ ይጠብቁ…' : 'Please wait…')
                    : '${am ? 'ጀምር' : 'Start'}: ${id.replaceAll('_', ' ').toUpperCase()}'),
              ),
            ),
        ],
      ),
    );
  }
}
