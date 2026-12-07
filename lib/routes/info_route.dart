import 'package:flutter/material.dart';
import 'package:sagahelper/components/extra/extra_card.dart';
import 'package:sagahelper/components/saga_empty.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/core/stories/story_routes.dart';

/// Registro de las cards de Extra. Cada feature nueva añade una entrada aquí.
const List<ExtraEntry> kExtraEntries = [
  ExtraEntry(
    title: 'Stories',
    subtitle: 'Main story, events and operator records',
    route: kStoriesRoute,
    icon: Icons.menu_book_outlined,
    fit: BoxFit.cover,
    backgrounds: [
      'assets/extra/stories/story_cg_amiya.jpg',
      'assets/extra/stories/story_cg_lungmen.jpg',
      'assets/extra/stories/story_cg_kaltsit.jpg',
      'assets/extra/stories/story_cg_rhodes.jpg',
    ],
  ),
  ExtraEntry(
    title: 'Items',
    subtitle: 'Every item in the game',
    route: '/extra/items',
    icon: Icons.inventory_2_outlined,
    backgrounds: [
      'assets/extra/items/MTL_SKILL1.png',
      'assets/extra/items/GOLD.png',
      'assets/extra/items/mod_unlock_token.png',
      'assets/extra/items/sprite_exp_card_t4.png',
    ],
  ),
  ExtraEntry(
    title: 'Enemies & Entities',
    subtitle: 'Enemies, summons, traps and more',
    route: '/extra/entities',
    icon: Icons.pest_control,
    backgrounds: [
      'assets/extra/enemies/enemy_1007_slime.png',
      'assets/extra/enemies/enemy_1000_gopro.png',
      'assets/extra/enemies/enemy_1004_mslime.png',
      'assets/extra/enemies/enemy_1021_bslime.png',
      'assets/extra/enemies/enemy_1001_bigbo.png',
    ],
  ),
];

class InfoPage extends StatelessWidget {
  const InfoPage({super.key});

  /// Proporción de las cards: vertical en móvil, panorámica en ventanas anchas.
  static const double _compactAspect = 0.78;
  static const double _wideAspect = 1.45;

  @override
  Widget build(BuildContext context) {
    final bool wide = !context.isCompact;

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        title: const Text('Extra'),
        backgroundColor: Theme.of(context)
            .colorScheme
            .surfaceContainerLow
            .withValues(alpha: 0.2),
        elevation: 0,
      ),
      body: SafeArea(
        child: kExtraEntries.isEmpty
            ? const SagaEmpty(message: 'Nothing here yet')
            : Center(
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(maxWidth: wide ? 1100 : double.infinity),
                  child: GridView.builder(
                    padding: EdgeInsets.fromLTRB(
                      wide ? 24.0 : 12.0,
                      12.0,
                      wide ? 24.0 : 12.0,
                      MediaQuery.paddingOf(context).bottom + 24.0,
                    ),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: wide ? _wideAspect : _compactAspect,
                      mainAxisSpacing: wide ? 18.0 : 10.0,
                      crossAxisSpacing: wide ? 18.0 : 10.0,
                    ),
                    itemCount: kExtraEntries.length,
                    itemBuilder: (BuildContext context, int index) {
                      return ExtraCard(entry: kExtraEntries[index]);
                    },
                  ),
                ),
              ),
      ),
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    );
  }
}
