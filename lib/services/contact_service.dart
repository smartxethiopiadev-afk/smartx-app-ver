import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Centralized Contact & External App Launcher Service
/// Handles dialer (tel:), email client (mailto:), and messaging intents
/// with rock-solid fallback logic and Android 11+ compatibility.
class ContactService {
  static const String developerPhone = '+251900297614';
  static const String developerEmail = 'habtamu.yifiru.official@gmail.com';
  static const String developerTelegram = 'https://t.me/habtamuyifiru';

  /// Launches the native phone dialer application with the phone number pre-filled.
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
      debugPrint('[ContactService] Error launching phone dialer: $e');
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

  /// Launches the native email application (e.g. Gmail, Mail app) with recipient and subject.
  static Future<void> emailDeveloper(
    BuildContext context, {
    String subject = 'Smart Learn Ethiopia Inquiry',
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
      debugPrint('[ContactService] Error launching email app: $e');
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

  /// Opens Telegram chat in Telegram app or web browser.
  static Future<void> openTelegram(BuildContext context) async {
    final Uri uri = Uri.parse(developerTelegram);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri);
      }
    } catch (_) {
      try {
        await launchUrl(uri);
      } catch (_) {}
    }
  }
}
