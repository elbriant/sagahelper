import 'package:flutter/material.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/responsive.dart';

class CustomTabBar extends StatelessWidget implements PreferredSizeWidget {
  final TabController? controller;
  final List<Tab> tabs;
  final bool isTransparent;
  const CustomTabBar({
    super.key,
    this.controller,
    required this.tabs,
    this.isTransparent = false,
  });

  @override
  Size get preferredSize => TabBar(tabs: tabs).preferredSize;

  @override
  Widget build(BuildContext context) {
    final Widget tabBar = TabBar(
      controller: controller ?? DefaultTabController.maybeOf(context),
      dividerColor: Colors.transparent,
      tabs: tabs,
    );

    // Compact: stock full-width bar (parity with the original layout).
    if (context.isCompact) {
      if (isTransparent) {
        return TranslucentWidget(
          child: Container(
            color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.5),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                child: tabBar,
              ),
            ),
          ),
        );
      }
      return Container(
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
            child: tabBar,
          ),
        ),
      );
    }

    // Non-compact (R4): floating pill — max 560 wide, radius 24, same treatment
    // as the bottom navigation pill from R1.
    // NOTE: Center(heightFactor: 1.0) is load-bearing — with a null heightFactor
    // Center expands to the slot's maxHeight (808) and vertically centers the
    // pill mid-screen instead of pinning it to the bottom.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 12),
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.30),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Material(
                color: isTransparent
                    ? Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.5)
                    : Theme.of(context).colorScheme.surfaceContainer,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: tabBar,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
