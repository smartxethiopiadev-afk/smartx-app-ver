import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'content_support_service.dart';

class SupabaseEndpoint {
  final String name;
  final String url;
  final String publishableKey;

  const SupabaseEndpoint({
    required this.name,
    required this.url,
    required this.publishableKey,
  });

  bool get isConfigured =>
      url.trim().startsWith('https://') &&
      publishableKey.trim().isNotEmpty &&
      !url.contains('YOUR_BACKUP');
}

/// Manages Primary + Backup Supabase databases using `publishableKey`
/// with automatic failover on network, quota, paused-project, or 5xx errors.
class SupabaseFailoverService {
  static int _activeIndex = 0;
  static final Map<int, SupabaseClient> _backupClients = {};

  
  static List<SupabaseEndpoint> get endpoints {
    final list = <SupabaseEndpoint>[
      const SupabaseEndpoint(
        name: 'primary',
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabasePublishableKey,
      ),
    ];  
    
    
    for (var i = 0; i < AppConfig.backupSupabaseEndpoints.length; i++) {
      final raw = AppConfig.backupSupabaseEndpoints[i];
      final ep = SupabaseEndpoint(
        name: 'backup_${i + 1}',
        url: (raw['url'] ?? '').trim(),
        publishableKey: (raw['publishableKey'] ?? '').trim(),
      );
      if (ep.isConfigured) {
        list.add(ep);
      }
    }
    return list;
  }

  static SupabaseEndpoint get activeEndpoint {
    final all = endpoints;
    if (_activeIndex >= all.length) _activeIndex = 0;
    return all[_activeIndex];
  }

  /// Initializes the primary Supabase singleton with `publishableKey`.
  static Future<void> initializePrimary() async {
    final primary = endpoints.first;
    if (!Supabase.instance.isInitialized) {
      await Supabase.initialize(
        url: primary.url,
        publishableKey: primary.publishableKey,
      ).timeout(const Duration(seconds: 5));
    }
  }

  /// Returns the currently active SupabaseClient (Primary or active Backup).
  static SupabaseClient get client {
    if (_activeIndex == 0 && Supabase.instance.isInitialized) {
      return Supabase.instance.client;
    }
    final ep = activeEndpoint;
    if (_activeIndex == 0 && !Supabase.instance.isInitialized) {
      return _backupClients.putIfAbsent(
        0,
        () => SupabaseClient(ep.url, ep.publishableKey),
      );
    }
    return _backupClients.putIfAbsent(
      _activeIndex,
      () => SupabaseClient(ep.url, ep.publishableKey),
    );
  }

  static SupabaseClient _clientAt(int index) {
    if (index == 0 && Supabase.instance.isInitialized) {
      return Supabase.instance.client;
    }
    final ep = endpoints[index];
    return _backupClients.putIfAbsent(
      index,
      () => SupabaseClient(ep.url, ep.publishableKey),
    );
  }

  /// Determines if an error is an infrastructure/quota/network outage
  /// (meaning we should fail over) vs a business/input error.
  static bool _shouldFailover(Object error) {
    if (error is TimeoutException) return true;
    if (error is PostgrestException) {
      final code = (error.code ?? '').trim().toUpperCase();
      final msg = error.message.toLowerCase();
      // Do NOT fail over on normal SQL constraint/validation codes
      if (code == '23505' ||
          code == '23514' ||
          code == '22P02' ||
          code == '23502' ||
          code == 'PGRST202' ||
          code == '42883') {
        return false;
      }
      if (msg.contains('paused') ||
          msg.contains('quota') ||
          msg.contains('exceeded') ||
          msg.contains('rate limit') ||
          msg.contains('service unavailable') ||
          msg.contains('bad gateway') ||
          msg.contains('gateway timeout') ||
          code.startsWith('5') ||
          code == '429' ||
          code == '402') {
        return true;
      }
      return false;
    }

    final lower = error.toString().toLowerCase();
    return lower.contains('socketexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection refused') ||
        lower.contains('connection reset') ||
        lower.contains('failed to fetch') ||
        lower.contains('503') ||
        lower.contains('502') ||
        lower.contains('504') ||
        lower.contains('429') ||
        lower.contains('402') ||
        lower.contains('paused');
  }

  /// Executes a Supabase operation and automatically fails over across
  /// configured databases if the active database is unreachable or down.
  static Future<T> runWithFailover<T>(
    Future<T> Function(SupabaseClient client) action,
  ) async {
    final all = endpoints;
    Object? lastError;

    for (var offset = 0; offset < all.length; offset++) {
      final idx = (_activeIndex + offset) % all.length;
      final ep = all[idx];
      try {
        final result = await action(_clientAt(idx));
        if (_activeIndex != idx) {
          _activeIndex = idx;
          debugPrint('[SupabaseFailover] Switched active DB to ${ep.name}');
        }
        return result;
      } catch (e) {
        lastError = e;
        if (!_shouldFailover(e) || offset == all.length - 1) {
          rethrow;
        }
        debugPrint(
            '[SupabaseFailover] ${ep.name} failed ($e); failing over to next DB...');
      }
    }
    throw lastError ?? StateError('All Supabase endpoints failed.');
  }

  /// Executes an RPC call with automatic database failover.
  static Future<dynamic> rpc(
    String fn, {
    Map<String, dynamic>? params,
    Duration timeout = const Duration(seconds: 9),
  }) {
    return runWithFailover(
      (c) => c.rpc(fn, params: params).timeout(timeout),
    );
  }

  static void resetToPrimary() {
    _activeIndex = 0;
  }
}
  