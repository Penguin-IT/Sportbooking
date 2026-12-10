import 'package:flutter/material.dart';

import '../../core/session_api.dart';
import '../../core/theme/app_theme.dart';
import 'venue_model.dart';

class VenueImage extends StatelessWidget {
  const VenueImage({
    super.key,
    required this.venue,
    this.width,
    this.height,
    this.borderRadius,
    this.iconSize = 38,
  });

  final Venue venue;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final url = resolveApiUrl(venue.imageUrl);
    final Widget fallback = Container(
      width: width,
      height: height,
      color: const Color(0xFFE5EFE6),
      alignment: Alignment.center,
      child: Icon(
        sportIcon(venue.sport),
        size: iconSize,
        color: AppTheme.green,
      ),
    );

    final Widget content = url.isEmpty
        ? fallback
        : Image.network(
            url,
            width: width,
            height: height,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return Container(
                width: width,
                height: height,
                color: const Color(0xFFE5EFE6),
                alignment: Alignment.center,
                child: const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.green,
                  ),
                ),
              );
            },
            errorBuilder: (_, _, _) => fallback,
          );

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: content);
    }
    return content;
  }
}