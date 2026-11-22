import 'package:material_ui/material_ui.dart';
import '../models/video_model.dart';
import 'locked_unit_paywall_dialog.dart';

/// Unified App Video & Locked Unit Pop-up Dialog
/// Fully unified with LockedUnitPaywallDialog as requested ("unit lock pop up ጋር አንድ ይሁን").
class AppVideoPopupDialog extends StatelessWidget {
  final VideoModel? video;
  final String? customTitle;
  final String? customSubtitle;
  final int? grade;
  final String? subject;
  final int? unitNumber;
  final bool isDarkMode;
  final String languageCode;
  final VoidCallback? onUnlocked;

  const AppVideoPopupDialog({
    super.key,
    this.video,
    this.customTitle,
    this.customSubtitle,
    this.grade,
    this.subject,
    this.unitNumber,
    required this.isDarkMode,
    required this.languageCode,
    this.onUnlocked,
  });

  /// Presents the Unified Locked Unit & Video Pop-up Dialog
  static Future<void> show(
    BuildContext context, {
    VideoModel? video,
    String? customTitle,
    String? customSubtitle,
    int? grade,
    String? subject,
    int? unitNumber,
    required bool isDarkMode,
    required String languageCode,
    VoidCallback? onUnlocked,
  }) async {
    return LockedUnitPaywallDialog.show(
      context,
      grade: grade ?? video?.grade ?? 10,
      subject: subject ?? video?.subject ?? (video?.title ?? 'Subject'),
      unitNumber: unitNumber ?? video?.unitNumber ?? 1,
      customTitle: customTitle ?? video?.title,
      customSubtitle: customSubtitle,
      isDarkMode: isDarkMode,
      languageCode: languageCode,
      onUnlocked: onUnlocked,
      video: video,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LockedUnitPaywallDialog(
      grade: grade ?? video?.grade ?? 10,
      subject: subject ?? video?.subject ?? (video?.title ?? 'Subject'),
      unitNumber: unitNumber ?? video?.unitNumber ?? 1,
      customTitle: customTitle ?? video?.title,
      customSubtitle: customSubtitle,
      isDarkMode: isDarkMode,
      languageCode: languageCode,
      onUnlocked: onUnlocked,
      video: video,
    );
  }
}
