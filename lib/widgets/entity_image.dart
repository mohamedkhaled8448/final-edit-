import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/api/api_service.dart';

/// Shared image widget for books, rooms, and anything else backed by a
/// remote URL. Uses Image.network with cacheWidth/cacheHeight pinned to the
/// display size so a 1200px cover does not sit in RAM at 96px.
class EntityImage extends StatelessWidget {
  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final IconData fallbackIcon;
  final BorderRadius? borderRadius;

  const EntityImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fallbackIcon = Icons.image_not_supported_outlined,
    this.borderRadius,
  });

  /// Turn a possibly-relative path into a full URL. Absolute URLs pass through.
  static String? resolve(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    if (raw.startsWith('/')) return '${ApiService.hostUrl}$raw';
    return '${ApiService.hostUrl}/$raw';
  }

  @override
  Widget build(BuildContext context) {
    final resolved = resolve(url);
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final cacheW = width != null ? (width! * dpr).round() : null;
    final cacheH = height != null ? (height! * dpr).round() : null;

    Widget image;
    if (resolved == null) {
      image = _fallback(context);
    } else {
      image = Image.network(
        resolved,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheW,
        cacheHeight: cacheH,
        gaplessPlayback: true,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _placeholder(context);
        },
        errorBuilder: (context, error, stackTrace) {
          if (kDebugMode) debugPrint('EntityImage error for $resolved: $error');
          return _fallback(context);
        },
      );
    }

    if (borderRadius != null) {
      image = ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }

  Widget _placeholder(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    );
  }

  Widget _fallback(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(fallbackIcon, size: 40, color: scheme.onSurfaceVariant),
    );
  }
}
