import 'dart:io';

import 'package:flutter/services.dart';

/// Pure Dart loopback HTTP server for serving bundled WebView assets 100% offline.
class OfflineWebServer {
  OfflineWebServer._();
  static final OfflineWebServer instance = OfflineWebServer._();

  HttpServer? _server;

  String get stageUrl {
    final port = _server?.port ?? 0;
    return 'http://127.0.0.1:$port/index.html';
  }

  Future<void> ensureStarted() async {
    if (_server != null) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_handleRequest);
    _server = server;
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      var relPath = request.uri.path;
      if (relPath.isEmpty || relPath == '/') {
        relPath = '/index.html';
      }
      if (relPath.contains('..')) {
        request.response.statusCode = HttpStatus.forbidden;
        await request.response.close();
        return;
      }

      final assetKey = 'assets/web$relPath';
      final data = await rootBundle.load(assetKey);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );

      request.response.headers.set('Content-Type', _mimeType(relPath));
      request.response.headers.set('Cache-Control', 'no-store');
      request.response.add(bytes);
      await request.response.close();
    } catch (_) {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    }
  }

  String _mimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.html')) return 'text/html; charset=utf-8';
    if (lower.endsWith('.js')) return 'application/javascript; charset=utf-8';
    if (lower.endsWith('.css')) return 'text/css; charset=utf-8';
    if (lower.endsWith('.woff2')) return 'font/woff2';
    if (lower.endsWith('.svg')) return 'image/svg+xml';
    if (lower.endsWith('.png')) return 'image/png';
    return 'application/octet-stream';
  }
}
