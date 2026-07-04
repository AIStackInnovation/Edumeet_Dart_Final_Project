import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Parse a CSS-ish color string (#rgb, #rrggbb) into a [Color].
Color? parseHexColor(String? value) {
  if (value == null) return null;
  var hex = value.trim();
  if (!hex.startsWith('#')) return null;
  hex = hex.substring(1);
  if (hex.length == 3) {
    hex = hex.split('').map((c) => '$c$c').join();
  }
  if (hex.length == 6) hex = 'FF$hex';
  final intVal = int.tryParse(hex, radix: 16);
  return intVal == null ? null : Color(intVal);
}

/// Circular avatar with network image or navy→blue gradient fallback.
/// Same public API as original Avatar.
class Avatar extends StatefulWidget {
  final String name;
  final String? avatarColor;
  final String? avatarUrl;
  final double size;

  const Avatar({
    super.key,
    required this.name,
    this.avatarColor,
    this.avatarUrl,
    this.size = 40,
  });

  @override
  State<Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<Avatar> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final color = parseHexColor(widget.avatarColor);
    final initial = widget.name.trim().isEmpty
        ? '?'
        : widget.name.trim()[0].toUpperCase();
    final hasImage = widget.avatarUrl != null && widget.avatarUrl!.isNotEmpty;
    final imageProvider = hasImage
        ? CachedNetworkImageProvider(widget.avatarUrl!)
        : null;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: widget.size,
        height: widget.size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          gradient: color == null && !hasImage ? kBrandGradient : null,
          image: imageProvider != null
              ? DecorationImage(image: imageProvider, fit: BoxFit.cover)
              : null,
          border: Border.all(
            color: _hover
                ? AppColors.primary
                : (Theme.of(context).brightness == Brightness.dark
                    ? AppColors.darkBorder
                    : AppColors.border),
            width: _hover ? 2 : 1.5,
          ),
          boxShadow: _hover ? AppShadows.card : null,
        ),
        child: hasImage
            ? null
            : Text(
                initial,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: widget.size * 0.42,
                ),
              ),
      ),
    );
  }
}
