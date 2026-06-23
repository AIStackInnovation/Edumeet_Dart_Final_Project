import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';

import '../theme/app_theme.dart';
import 'spinner.dart';

/// In-app PDF viewer — ported from components/PdfViewer.tsx.
/// Fetches the document bytes (with the ngrok-skip header used by the web app)
/// and renders them with pdfx.
class PdfViewer extends StatefulWidget {
  final String url;
  const PdfViewer({super.key, required this.url});

  @override
  State<PdfViewer> createState() => _PdfViewerState();
}

class _PdfViewerState extends State<PdfViewer> {
  PdfControllerPinch? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    try {
      final res = await http.get(
        Uri.parse(widget.url),
        headers: {'ngrok-skip-browser-warning': 'true'},
      );
      if (res.statusCode >= 400) {
        throw Exception('Failed to load PDF (${res.statusCode})');
      }
      final doc = PdfDocument.openData(res.bodyBytes);
      if (!mounted) return;
      setState(() => _controller = PdfControllerPinch(document: doc));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Could not load this document.');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Text(_error!,
            style: const TextStyle(color: AppColors.ink500)),
      );
    }
    if (_controller == null) {
      return const Center(child: Spinner(size: 32));
    }
    return PdfViewPinch(controller: _controller!);
  }
}
