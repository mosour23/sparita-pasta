import 'package:flutter/material.dart';

/// Animated placeholder shaped like a menu card while the catalog loads.
class DishCardSkeleton extends StatefulWidget {
  const DishCardSkeleton({super.key});

  @override
  State<DishCardSkeleton> createState() => _DishCardSkeletonState();
}

class _DishCardSkeletonState extends State<DishCardSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Opacity(
        opacity: 0.55 + (_controller.value * 0.35),
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            _placeholder(width: 92, height: 92, radius: 16),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _placeholder(width: 150, height: 16, radius: 8),
                  const SizedBox(height: 10),
                  _placeholder(width: double.infinity, height: 12, radius: 6),
                  const SizedBox(height: 7),
                  _placeholder(width: 112, height: 12, radius: 6),
                  const SizedBox(height: 14),
                  _placeholder(width: 72, height: 16, radius: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder({
    required double width,
    required double height,
    required double radius,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
