import 'package:flutter/material.dart';
import 'package:sagahelper/core/responsive.dart';

/// Limits and centers [child] on medium/expanded windows so list/reading pages
/// do not stretch edge-to-edge. On compact windows the child is returned
/// untouched.
class ConstrainedContent extends StatelessWidget {
  const ConstrainedContent({
    super.key,
    required this.maxWidth,
    required this.child,
  });

  /// Maximum content width (excluding the horizontal gutter).
  final double maxWidth;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.isCompact) return child;

    // Gutter outside the maxWidth box so `maxWidth` IS the content width,
    // matching `context.centerInsetFor()` used by the settings sub-pages.
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: context.contentGutter),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}
