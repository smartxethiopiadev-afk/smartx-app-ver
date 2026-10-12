import 'package:flutter/material.dart';
import '../models/video_model.dart';
import 'locked_unit_paywall_dialog.dart';

/// AppVideoPopupDialog redirects directly to the unified LockedUnitPaywallDialog.
/// The legacy auto-playing video popup is completely removed.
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

  /// Opens the unified LockedUnitPaywallDialog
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
      subject: subject ?? video?.subject ?? 'Subject',
      unitNumber: unitNumber ?? video?.unitNumber ?? 1,
      customTitle: customTitle,
      customSubtitle: customSubtitle,
      isDarkMode: isDarkMode,
      languageCode: languageCode,
      onUnlocked: onUnlocked,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LockedUnitPaywallDialog(
      grade: grade ?? video?.grade ?? 10,
      subject: subject ?? video?.subject ?? 'Subject',
      unitNumber: unitNumber ?? video?.unitNumber ?? 1,
      customTitle: customTitle,
      customSubtitle: customSubtitle,
      isDarkMode: isDarkMode,
      languageCode: languageCode,
      onUnlocked: onUnlocked,
    );
  }
}
