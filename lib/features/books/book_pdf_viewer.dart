import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:screen_capture_event/screen_capture_event.dart';
import 'package:screen_protector/screen_protector.dart';

import '../../models/book.dart';

/// Full-screen PDF viewer. Today all books resolve to a single bundled sample
/// PDF (assets/pdfs/sample_book.pdf). Once per-book PDFs exist, swap the
/// `_resolvePdfPath` implementation to read from `book.pdfUrl` or similar.
class BookPdfViewer extends StatefulWidget {
  final Book book;

  const BookPdfViewer({super.key, required this.book});

  @override
  State<BookPdfViewer> createState() => _BookPdfViewerState();
}

class _BookPdfViewerState extends State<BookPdfViewer> {
  static const _sampleAssetPath = 'assets/pdfs/sample_book.pdf';
  static const _warningDuration = Duration(seconds: 3);

  Future<String>? _pdfPathFuture;
  int? _totalPages;
  int _currentPage = 0;

  final _captureListener = ScreenCaptureEvent();
  Timer? _warningTimer;
  bool _captureWarningActive = false;

  @override
  void initState() {
    super.initState();
    _pdfPathFuture = _resolvePdfPath();
    _enableScreenProtection();
    _startCaptureListener();
  }

  @override
  void dispose() {
    _warningTimer?.cancel();
    _captureListener.dispose();
    _disableScreenProtection();
    super.dispose();
  }

  /// Android: FLAG_SECURE blocks screenshots and screen recording entirely.
  /// iOS: hardware-button screenshots cannot be blocked, but this hides the
  /// content from screen recording and the app-switcher preview.
  Future<void> _enableScreenProtection() async {
    await ScreenProtector.preventScreenshotOn();
    await ScreenProtector.protectDataLeakageWithBlur();
  }

  Future<void> _disableScreenProtection() async {
    await ScreenProtector.preventScreenshotOff();
    await ScreenProtector.protectDataLeakageWithBlurOff();
  }

  /// iOS can't prevent hardware-button screenshots, but it notifies us
  /// afterwards. Blur the page and warn the user; resume after a few seconds.
  void _startCaptureListener() {
    _captureListener.addScreenShotListener((_) => _triggerCaptureWarning(
          message: 'Screenshots of this book are not allowed.',
        ));
    _captureListener.addScreenRecordListener((recording) {
      if (recording) {
        _triggerCaptureWarning(
          message: 'Screen recording of this book is not allowed.',
        );
      }
    });
    _captureListener.watch();
  }

  void _triggerCaptureWarning({required String message}) {
    if (!mounted) return;
    _warningTimer?.cancel();
    setState(() => _captureWarningActive = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: _warningDuration,
      ),
    );
    _warningTimer = Timer(_warningDuration, () {
      if (!mounted) return;
      setState(() => _captureWarningActive = false);
    });
  }

  Future<String> _resolvePdfPath() async {
    final bytes = await rootBundle.load(_sampleAssetPath);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/sample_book.pdf');
    if (!await file.exists() || await file.length() != bytes.lengthInBytes) {
      await file.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
    }
    return file.path;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.book.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_totalPages != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: Text(
                    '${_currentPage + 1} / $_totalPages',
                    style: TextStyle(
                      fontSize: 12, 
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          FutureBuilder<String>(
            future: _pdfPathFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return Center(
                  child: Text('Failed to open PDF: ${snapshot.error}'),
                );
              }
              return PDFView(
                filePath: snapshot.data!,
                enableSwipe: true,
                swipeHorizontal: false,
                autoSpacing: true,
                pageFling: true,
                onRender: (pages) => setState(() => _totalPages = pages),
                onPageChanged: (page, _) =>
                    setState(() => _currentPage = page ?? 0),
                onError: (error) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('PDF error: $error')),
                  );
                },
              );
            },
          ),
          if (_captureWarningActive)
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  color: Colors.black.withOpacity(0.45),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withOpacity(0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.no_photography_rounded, 
                          size: 56, 
                          color: Color(0xFFEF4444),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Capture Blocked',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          'Screenshots or screen recordings are not allowed for this copyright protected content.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.7),
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
