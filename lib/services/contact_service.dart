import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Centralized Contact & Native App Launcher Service (Dart only)
/// Handles phone dialer (tel:), email client (mailto:), and Telegram
/// with robust fallback mechanisms and clipboard copy support.
class ContactService {
  static const String developerName = 'Habtamu Yifiru';
  static const String developerPhone = '0992480372';
  static const String developerEmail = 'support@ethioconcept.app';
  static const String developerTelegram = '@HabIT_Dev';
  static const String developerTelegramUrl = 'https://t.me/HabIT_Dev';

  /// Launches native phone app dialer with pre-filled phone number
  static Future<void> callDeveloper(BuildContext context, {bool isAmharic = true}) async {
    final cleanPhone = developerPhone.replaceAll(RegExp(r'[^\d+]'), '');
    final Uri uri = Uri(scheme: 'tel', path: cleanPhone);

    bool launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!launched) {
        launched = await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('[ContactService] Dial intent error: $e');
      try {
        launched = await launchUrl(uri);
      } catch (_) {
        launched = false;
      }
    }

    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: developerPhone));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAmharic
                      ? 'የስልክ ቁጥሩ ተቀድቷል፡ $developerPhone (በስልክ መደወያዎ ላይ ይለጥፉ)'
                      : 'Phone number copied: $developerPhone (paste into phone app)',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  /// Launches native email client app with pre-filled recipient and subject
  static Future<void> emailDeveloper(
    BuildContext context, {
    String subject = 'Ethio Concept Center Inquiry',
    bool isAmharic = true,
  }) async {
    final Uri uri = Uri(
      scheme: 'mailto',
      path: developerEmail,
      queryParameters: {'subject': subject},
    );

    bool launched = false;
    try {
      if (await canLaunchUrl(uri)) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (!launched) {
        launched = await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('[ContactService] Email intent error: $e');
      try {
        launched = await launchUrl(uri);
      } catch (_) {
        launched = false;
      }
    }

    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: developerEmail));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.email_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAmharic
                      ? 'የኢሜይል አድራሻው ተቀድቷል፡ $developerEmail'
                      : 'Email copied: $developerEmail',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF0284C7),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  /// Opens developer Telegram @HabIT_Dev or copies username on fallback
  static Future<void> openTelegram(BuildContext context, {bool isAmharic = true}) async {
    final Uri uri = Uri.parse(developerTelegramUrl);
    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[ContactService] Telegram launch error: $e');
      launched = false;
    }

    if (!launched) {
      await Clipboard.setData(const ClipboardData(text: developerTelegram));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.send_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAmharic
                      ? 'የቴሌግራም መለያ ተቀድቷል፡ $developerTelegram'
                      : 'Telegram username copied: $developerTelegram',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF0284C7),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }
}
