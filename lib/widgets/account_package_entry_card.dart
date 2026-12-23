import 'package:material_ui/material_ui.dart';
import '../screens/payment_receipt_control_screen.dart';
import '../services/subscription_service.dart';
import 'account_upgrade_dialog.dart';

/// Single Account-tab tile that opens the Payment & Packages page.
class AccountPackageEntryCard extends StatefulWidget {
  final bool isDarkMode;
  final String languageCode;
  final bool isRegistered;
  final int defaultGrade;
  final VoidCallback? onStatusChanged;

  const AccountPackageEntryCard({
    super.key,
    required this.isDarkMode,
    required this.languageCode,
    required this.isRegistered,
    this.defaultGrade = 9,
    this.onStatusChanged,
  });

  @override
  State<AccountPackageEntryCard> createState() =>
      _AccountPackageEntryCardState();
}

class _AccountPackageEntryCardState extends State<AccountPackageEntryCard> {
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

  Future<void> _open() async {
    if (!widget.isRegistered) {
      await AccountUpgradeDialog.show(
        context,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
        initialGrade: widget.defaultGrade,
        onSuccess: () => widget.onStatusChanged?.call(),
      );
    } else {
      await PaymentReceiptControlScreen.open(
        context,
        isDarkMode: widget.isDarkMode,
        languageCode: widget.languageCode,
        defaultGrade: widget.defaultGrade,
      );
    }
    widget.onStatusChanged?.call();
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final isAm = widget.languageCode == 'am';
    final ready = widget.isRegistered &&
        SubscriptionService.getPendingPackagesSync().isNotEmpty;
    final accent = ready ? const Color(0xFF10B981) : const Color(0xFF2563EB);

    return Material(
      color: widget.isDarkMode ? const Color(0xFF1E293B) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: accent.withValues(alpha: 0.6), width: 1.4),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: _open,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: accent,
          child: Icon(
            ready ? Icons.rocket_launch_rounded : Icons.receipt_long_rounded,
            color: Colors.white,
          ),
        ),
        title: Text(
          isAm ? 'ክፍያ እና ፓኬጅ' : 'Payment & Packages',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
        ),
        subtitle: Text(
          ready
              ? (isAm
                  ? '🎉 ፓኬጅዎ ለመጀመር ዝግጁ ነው'
                  : '🎉 Your package is ready to start')
              : (isAm
                  ? 'ደረሰኝ ይላኩ፣ ፓኬጅ ያስጀምሩ'
                  : 'Upload receipt, start your package'),
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: accent),
      ),
    );
  }
}
