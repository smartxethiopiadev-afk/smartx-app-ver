import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'hugging_face_service.dart';

/// Progress callback: bytes received so far and total bytes (0 when unknown).
typedef FastProgress = void Function(int received, int total);

/// Fast file downloader for Hugging Face (and any HTTP host that supports
/// `Range` requests).
///
/// * Splits the file into 2 MB chunks and downloads up to [maxConnections]
///   chunks in parallel (usually 2-4x faster than a single connection).
/// * Writes straight to disk (never holds the video in RAM).
/// * Retries a broken chunk and resumes from the byte where it stopped.
/// * Falls back to a normal single-stream download when the server does not
///   support ranges, or when the parallel attempt fails.
class FastDownloader {
  static const int chunkSize = 4 * 1024 * 1024;
  static const int maxConnections = 8;
  static const int _minParallelBytes = 1024 * 1024;
  static const int _maxChunkAttempts = 4;

  /// Downloads [url] into [target]. Returns the number of bytes written.
  static Future<int> download({
    required String url,
    required File target,
    FastProgress? onProgress,
    int connections = maxConnections,
  }) async {
    final http.Client client = HuggingFaceService.createClient(
      connectionTimeout: const Duration(seconds: 30),
    );
    try {
      final _Probe probe = await _probe(client, url);

      if (probe.acceptsRanges && probe.total >= _minParallelBytes) {
        try {
          return await _parallel(
            client: client,
            // Skip the redirect on every chunk: go straight to the file server.
            url: await _resolveRedirects(client, url),
            target: target,
            total: probe.total,
            connections: connections,
            onProgress: onProgress,
          );
        } catch (e) {
          debugPrint('[FastDownloader] parallel failed, using single: $e');
          if (await target.exists()) await target.delete();
        }
      }

      return await _single(
        client: client,
        url: url,
        target: target,
        onProgress: onProgress,
      );
    } finally {
      client.close();
    }
  }

  // ---------------------------------------------------------------------------
  // Probe: asks for the first byte only, learns total size + range support.
  // ---------------------------------------------------------------------------
  static Future<_Probe> _probe(http.Client client, String url) async {
    try {
      final req = http.Request('GET', Uri.parse(url));
      HuggingFaceService.applyHeaders(req);
      req.headers['Range'] = 'bytes=0-0';
      final resp = await client.send(req).timeout(const Duration(seconds: 25));

      // We only need the headers: cancel the body right away.
      final sub = resp.stream.listen((_) {});
      await sub.cancel();

      if (resp.statusCode == 206) {
        final cr = resp.headers['content-range'] ?? '';
        final slash = cr.lastIndexOf('/');
        final total = slash >= 0 ? int.tryParse(cr.substring(slash + 1)) : null;
        if (total != null && total > 0) {
          return _Probe(total: total, acceptsRanges: true);
        }
      }
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return _Probe(total: resp.contentLength ?? 0, acceptsRanges: false);
      }
      throw HttpException('Server answered ${resp.statusCode}');
    } on TimeoutException {
      return const _Probe(total: 0, acceptsRanges: false);
    }
  }

  static Future<String> _resolveRedirects(
      http.Client client, String url) async {
    var current = Uri.parse(url);
    try {
      for (var hop = 0; hop < 5; hop++) {
        final req = http.Request('GET', current)..followRedirects = false;
        _authorize(req);
        req.headers['Range'] = 'bytes=0-0';
        final resp = await client.send(req).timeout(const Duration(seconds: 15));
        final sub = resp.stream.listen((_) {});
        await sub.cancel();
        final location = resp.headers['location'];
        if (resp.statusCode < 300 ||
            resp.statusCode >= 400 ||
            location == null) {
          return current.toString();
        }
        current = current.resolve(location);
      }
    } catch (e) {
      debugPrint('[FastDownloader] redirect lookup skipped: $e');
    }
    return url;
  }

  /// The access token is sent only to Hugging Face itself. Redirect targets are
  /// already signed links and must not receive it.
  static void _authorize(http.BaseRequest req) {
    final host = req.url.host;
    if (host == 'huggingface.co' || host == 'hf.co') {
      HuggingFaceService.applyHeaders(req);
    }
  }

  // ---------------------------------------------------------------------------
  // Parallel chunked download.
  // ---------------------------------------------------------------------------
  static Future<int> _parallel({
    required http.Client client,
    required String url,
    required File target,
    required int total,
    required int connections,
    FastProgress? onProgress,
  }) async {
    if (await target.exists()) await target.delete();
    final RandomAccessFile raf = await target.open(mode: FileMode.write);
    await raf.truncate(total);

    // Disk writes are serialised (disk is far faster than the network).
    Future<void> writeChain = Future<void>.value();
    Future<void> writeAt(int offset, List<int> data) {
      writeChain = writeChain.then((_) async {
        await raf.setPosition(offset);
        await raf.writeFrom(data);
      });
      return writeChain;
    }

    final Uri uri = Uri.parse(url);
    final int chunks = (total / chunkSize).ceil();
    int nextChunk = 0;
    int received = 0;
    int lastTick = 0;
    Object? failure;

    void tick({bool force = false}) {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (force || now - lastTick >= 80) {
        lastTick = now;
        onProgress?.call(received, total);
      }
    }

    Future<void> worker() async {
      while (failure == null) {
        final int idx = nextChunk++;
        if (idx >= chunks) return;
        final int start = idx * chunkSize;
        final int end = math.min(start + chunkSize, total) - 1;
        int pos = start;
        int attempt = 0;

        while (failure == null) {
          try {
            final req = http.Request('GET', uri);
            _authorize(req);
            req.headers['Range'] = 'bytes=$pos-$end';
            final resp =
                await client.send(req).timeout(const Duration(seconds: 30));
            if (resp.statusCode != 206) {
              throw HttpException('Range not honoured (${resp.statusCode})');
            }
            await for (final chunk
                in resp.stream.timeout(const Duration(seconds: 20))) {
              await writeAt(pos, chunk);
              pos += chunk.length;
              received += chunk.length;
              tick();
            }
            if (pos != end + 1) throw const HttpException('Chunk ended early');
            break;
          } catch (e) {
            attempt++;
            if (attempt >= _maxChunkAttempts) {
              failure ??= e;
              return;
            }
            await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
          }
        }
      }
    }

    try {
      final int n = math.max(1, math.min(connections, chunks));
      await Future.wait(List.generate(n, (_) => worker()));
      await writeChain;
      if (failure != null) throw failure!;
      await raf.flush();
    } finally {
      await raf.close();
    }

    final int len = await target.length();
    if (len != total) {
      throw HttpException('Size mismatch ($len / $total)');
    }
    tick(force: true);
    return len;
  }

  // ---------------------------------------------------------------------------
  // Plain single-stream download (fallback).
  // ---------------------------------------------------------------------------
  static Future<int> _single({
    required http.Client client,
    required String url,
    required File target,
    FastProgress? onProgress,
  }) async {
    final req = http.Request('GET', Uri.parse(url));
    HuggingFaceService.applyHeaders(req);
    final resp = await client.send(req).timeout(const Duration(seconds: 60));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('Server answered ${resp.statusCode}');
    }
    final int total = resp.contentLength ?? 0;
    if (await target.exists()) await target.delete();
    final IOSink sink = target.openWrite();
    int received = 0;
    int lastTick = 0;
    try {
      await for (final chunk
          in resp.stream.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        received += chunk.length;
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - lastTick >= 80) {
          lastTick = now;
          onProgress?.call(received, total);
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (received <= 0) throw StateError('Downloaded file was empty.');
    onProgress?.call(received, total > 0 ? total : received);
    return received;
  }
}

class _Probe {
  final int total;
  final bool acceptsRanges;
  const _Probe({required this.total, required this.acceptsRanges});
}
