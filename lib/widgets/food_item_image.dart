import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';

class FoodItemImage extends StatelessWidget {
  final String assetPath;
  final String? networkUrl;
  final double width;
  final double height;
  final BoxFit fit;

  const FoodItemImage({
    super.key,
    required this.assetPath,
    required this.width,
    required this.height,
    this.networkUrl,
    this.fit = BoxFit.cover,
  });

  Widget _fallback() => Container(
        width: width,
        height: height,
        color: AppColors.primary.withValues(alpha: 0.1),
        child: const Icon(
          Icons.restaurant_rounded,
          color: AppColors.primary,
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (networkUrl != null && networkUrl!.isNotEmpty) {
      return Image.network(
        networkUrl!,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    }

    if (assetPath.isEmpty) return _fallback();

    if (assetPath.toLowerCase().endsWith('.svg')) {
      return SvgPicture.asset(
        assetPath,
        width: width,
        height: height,
        fit: fit,
        placeholderBuilder: (_) => _fallback(),
      );
    }

    return Image.asset(
      assetPath,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => _fallback(),
    );
  }
}
