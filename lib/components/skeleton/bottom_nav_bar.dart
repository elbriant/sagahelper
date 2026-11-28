import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/providers/config_provider.dart';

class BottomNavBar extends ConsumerWidget {
  final int selectedIndex;
  final ValueChanged<int?> onDestinationSelected;

  const BottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final translucentUi = ref.watch(configProvider.select((p) => p.useTranslucentUi));

    final child = NavigationBar(
      height: context.isCompact ? 80.0 : 72.0,
      backgroundColor:
          Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: translucentUi ? 0.5 : 1),
      labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
      onDestinationSelected: onDestinationSelected,
      selectedIndex: selectedIndex,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          label: 'Home',
          selectedIcon: Icon(Icons.home),
        ),
        NavigationDestination(
          icon: Icon(Icons.person_search_outlined),
          label: 'Operators',
          selectedIcon: Icon(Icons.person_search),
        ),
        NavigationDestination(
          icon: Icon(Icons.library_books_outlined),
          label: 'Extra',
          selectedIcon: Icon(Icons.library_books),
        ),
        NavigationDestination(
          icon: Icon(Icons.app_shortcut_outlined),
          label: 'Tools',
          selectedIcon: Icon(Icons.app_shortcut),
        ),
        NavigationDestination(
          icon: Icon(Icons.more_horiz_outlined),
          label: 'More',
          selectedIcon: Icon(Icons.more_horiz),
        ),
      ],
    );

    final bar = translucentUi
        ? TranslucentWidget(
            sigma: 3,
            child: child,
          )
        : child;

    if (context.isCompact) return bar;

    // heightFactor hugs the pill's own height. Without it, Align fills the
    // bottomNavigationBar slot, extendBody propagates that inflated height as
    // MediaQuery.padding.bottom, and SafeArea-based pages collapse to zero
    // height.
    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1.0,
      child: Padding(
        padding: EdgeInsets.only(bottom: 12 + MediaQuery.paddingOf(context).bottom),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: bar,
            ),
          ),
        ),
      ),
    );
  }
}
