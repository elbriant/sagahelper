import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sagahelper/components/entities/entity_tile.dart';
import 'package:sagahelper/core/entities/class_letters.dart';
import 'package:sagahelper/models/entities/catalog_entry.dart';
import 'package:sagahelper/models/entities/enemy_handbook.dart';
import 'package:sagahelper/models/entities/enemy_stats.dart';
import 'package:sagahelper/providers/entity_catalog_provider.dart';
import 'package:sagahelper/providers/enemy_stats_provider.dart';
import 'package:sagahelper/providers/style_provider.dart';
import 'package:sagahelper/utils/extensions.dart';
import 'package:styled_text/styled_text.dart';

/// Detalle de una entidad del catálogo.
class EntityDetailView extends ConsumerWidget {
  const EntityDetailView({super.key, required this.entry});

  final CatalogEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Color color = entityBorderColor(entry);
    final tagsAsArknights = ref.watch(styleProvider).tagsAsArknights;
    final List<CatalogEntry> catalog =
        ref.watch(entityCatalogProvider).asData?.value ??
            const <CatalogEntry>[];

    final List<CatalogEntry> variants = entry.kind == CatalogKind.enemy
        ? catalog
            .where((CatalogEntry candidate) => candidate.variantOf == entry.id)
            .toList()
        : const <CatalogEntry>[];

    String labelFor(String id) {
      for (final CatalogEntry candidate in catalog) {
        if (candidate.id == id) return candidate.name;
      }
      return id;
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16.0,
        MediaQuery.paddingOf(context).top + 8.0,
        16.0,
        24.0,
      ),
      children: [
        Center(
          child: Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: color, width: 2.0),
              color: color.withAlpha(25),
            ),
            clipBehavior: Clip.hardEdge,
            child: EntityImageWithFallback(
              key: ValueKey('detail-${entry.id}'),
              entry: entry,
              color: color,
              iconSize: 64.0,
              fit: entry.kind == CatalogKind.enemy
                  ? BoxFit.contain
                  : BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(height: 12.0),
        Text(
          entry.name,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
              ),
        ),
        const SizedBox(height: 6.0),
        Wrap(
          spacing: 6.0,
          runSpacing: 4.0,
          alignment: WrapAlignment.center,
          children: [
            _Chip(text: entityKindLabel(entry), color: color),
            if (entry.profession != null &&
                entry.profession!.toUpperCase() !=
                    entityKindLabel(entry).toUpperCase())
              _Chip(text: entry.profession!, color: color),
            if (entry.position != null)
              _Chip(text: _positionLabel(entry.position!), color: color),
            if (entry.enemyIndex != null)
              _Chip(text: 'Index ${entry.enemyIndex}', color: color),
            if (entry.rarity > 0 && entry.kind != CatalogKind.enemy)
              _Chip(
                text: '${entry.rarity}',
                icon: Icons.star_rounded,
                color: color,
              ),
            for (final String tag in entry.tags) _Chip(text: tag, color: color),
          ],
        ),
        if (entry.description.isNotEmpty) ...[
          const SizedBox(height: 16.0),
          StyledText(
            text: entry.description,
            tags: tagsAsArknights,
            async: true,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
        if (entry.traits.isNotEmpty) ...[
          const SizedBox(height: 16.0),
          _Section(title: 'Trait', color: color),
          for (final String trait in entry.traits)
            Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: StyledText(
                text: trait.akRichTextParser(),
                tags: tagsAsArknights,
                async: true,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
        ],
        if (entry.abilities.isNotEmpty) ...[
          const SizedBox(height: 16.0),
          _Section(title: 'Abilities', color: color),
          for (final String ability in entry.abilities)
            Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child:
                  Text(ability, style: Theme.of(context).textTheme.bodyMedium),
            ),
        ],
        if (entry.damageTypes.isNotEmpty) ...[
          const SizedBox(height: 16.0),
          _Section(title: 'Damage type', color: color),
          const SizedBox(height: 4.0),
          Wrap(
            spacing: 6.0,
            children: [
              for (final String type in entry.damageTypes)
                _Chip(text: _damageLabel(type), color: color),
            ],
          ),
        ],
        if (entry.kind == CatalogKind.enemy) _EnemyStatsSection(entry: entry),
        if (entry.kind != CatalogKind.enemy && entry.stats.isNotEmpty)
          _CharacterStatsSection(entry: entry),
        if (entry.linkedEnemyIds.isNotEmpty) ...[
          const SizedBox(height: 16.0),
          _Section(title: 'Related enemies', color: color),
          const SizedBox(height: 4.0),
          Wrap(
            spacing: 6.0,
            runSpacing: 4.0,
            children: [
              for (final String id in entry.linkedEnemyIds)
                _Chip(
                  text: labelFor(id),
                  color: color,
                  onTap: () => context.push('/extra/entities/$id'),
                ),
            ],
          ),
        ],
        if (entry.variantOf != null) ...[
          const SizedBox(height: 16.0),
          _Section(title: 'Variant of', color: color),
          const SizedBox(height: 4.0),
          Wrap(
            spacing: 6.0,
            children: [
              _Chip(
                text: labelFor(entry.variantOf!),
                color: color,
                onTap: () => context.push('/extra/entities/${entry.variantOf}'),
              ),
            ],
          ),
        ],
        if (variants.isNotEmpty) ...[
          const SizedBox(height: 16.0),
          _Section(title: 'Variants', color: color),
          const SizedBox(height: 4.0),
          Wrap(
            spacing: 6.0,
            runSpacing: 4.0,
            children: [
              for (final CatalogEntry variant in variants)
                _Chip(
                  text: variant.name,
                  color: color,
                  onTap: () => context.push('/extra/entities/${variant.id}'),
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _damageLabel(String type) => switch (type) {
        'PHYSIC' => 'Physical',
        'MAGIC' => 'Magic',
        'NO_DAMAGE' => 'No damage',
        'HEAL' => 'Heal',
        _ => type,
      };
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color, this.icon, this.onTap});

  final String text;
  final Color color;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6.0),
        border: Border.all(color: color.withAlpha(160)),
        color: color.withAlpha(25),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3.0),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6.0),
      child: content,
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color),
    );
  }
}

/// Bloque de stats de un enemigo: números base y letras de clase derivadas.
class _EnemyStatsSection extends ConsumerWidget {
  const _EnemyStatsSection({required this.entry});

  final CatalogEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Color color = entityBorderColor(entry);
    final AsyncValue<Map<String, EnemyStats>> statsAsync =
        ref.watch(enemyStatsProvider);
    final AsyncValue<EnemyHandbook> handbookAsync =
        ref.watch(enemyHandbookProvider);

    // La descarga de stats va aparte: mientras llega se avisa, y si no se
    // puede descargar el detalle sigue sin bloque.
    if (statsAsync.isLoading) {
      return Padding(
        padding: const EdgeInsets.only(top: 16.0),
        child: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8.0),
            Text(
              'Updating stats...',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final EnemyStats? stats = statsAsync.asData?.value[entry.id];
    if (stats == null) return const SizedBox.shrink();

    final List<dynamic> levelInfoList =
        handbookAsync.asData?.value.levelInfoList ?? const <dynamic>[];
    final Map<String, String> letters =
        enemyClassLetters(stats: stats, levelInfoList: levelInfoList);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16.0),
        _Section(title: 'Stats', color: color),
        const SizedBox(height: 6.0),
        Wrap(
          spacing: 8.0,
          runSpacing: 8.0,
          children: [
            _StatTile(
              label: 'HP',
              value: '${stats.maxHp}',
              letter: letters['HP'],
              color: color,
            ),
            _StatTile(
              label: 'ATK',
              value: '${stats.atk}',
              letter: letters['ATK'],
              color: color,
            ),
            _StatTile(
              label: 'DEF',
              value: '${stats.def}',
              letter: letters['DEF'],
              color: color,
            ),
            _StatTile(
              label: 'RES',
              value: '${stats.magicResistance.round()}%',
              letter: letters['RES'],
              color: color,
            ),
            _StatTile(
              label: 'Move speed',
              value: stats.moveSpeed.toStringAsFixed(1),
              letter: letters['Move speed'],
              color: color,
            ),
            _StatTile(
              label: 'Attack interval',
              value: '${stats.baseAttackTime.toStringAsFixed(1)}s',
              letter: letters['Attack interval'],
              color: color,
            ),
            _StatTile(
              label: 'Weight',
              value: '${stats.massLevel}',
              letter: null,
              color: color,
            ),
          ],
        ),
        if (letters.isNotEmpty) ...[
          const SizedBox(height: 6.0),
          Text(
            'Class letters are derived from the in-game stat ranges.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.outline,
              fontSize: 11,
            ),
          ),
        ],
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.letter,
    required this.color,
  });
  final String label;
  final String value;
  final String? letter;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      constraints: const BoxConstraints(minWidth: 92.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10.0),
        border: Border.all(color: color.withAlpha(120)),
        color: color.withAlpha(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2.0),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
              if (letter != null) ...[
                const SizedBox(width: 8.0),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6.0,
                    vertical: 2.0,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5.0),
                    color: color.withAlpha(60),
                  ),
                  child: Text(
                    letter!,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Stats base de una entidad de `character_table` (tokens, traps y operadores
/// no obtenibles): no pasan por el handbook de enemigos.
class _CharacterStatsSection extends StatelessWidget {
  const _CharacterStatsSection({required this.entry});

  final CatalogEntry entry;

  @override
  Widget build(BuildContext context) {
    final Color color = entityBorderColor(entry);
    final Map<String, num> stats = entry.stats;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16.0),
        _Section(title: 'Stats', color: color),
        const SizedBox(height: 6.0),
        Wrap(
          spacing: 8.0,
          runSpacing: 8.0,
          children: [
            if (entry.maxLevel != null)
              _StatTile(
                label: 'Max level',
                value: '${entry.maxLevel}',
                letter: null,
                color: color,
              ),
            if (stats['hp'] != null)
              _StatTile(
                label: 'HP',
                value: _statText(stats['hp']),
                letter: null,
                color: color,
              ),
            if (stats['atk'] != null)
              _StatTile(
                label: 'ATK',
                value: _statText(stats['atk']),
                letter: null,
                color: color,
              ),
            if (stats['def'] != null)
              _StatTile(
                label: 'DEF',
                value: _statText(stats['def']),
                letter: null,
                color: color,
              ),
            if (stats['res'] != null)
              _StatTile(
                label: 'RES',
                value: _statText(stats['res'], suffix: '%'),
                letter: null,
                color: color,
              ),
            if (stats['cost'] != null)
              _StatTile(
                label: 'DP cost',
                value: _statText(stats['cost']),
                letter: null,
                color: color,
              ),
            if (stats['block'] != null)
              _StatTile(
                label: 'Block',
                value: _statText(stats['block']),
                letter: null,
                color: color,
              ),
            if (stats['redeploy'] != null)
              _StatTile(
                label: 'Redeploy',
                value: _statText(stats['redeploy'], suffix: 's'),
                letter: null,
                color: color,
              ),
            if (stats['attackInterval'] != null)
              _StatTile(
                label: 'Attack interval',
                value: _statText(stats['attackInterval'], suffix: 's'),
                letter: null,
                color: color,
              ),
          ],
        ),
      ],
    );
  }
}

String _positionLabel(String position) => switch (position) {
      'MELEE' => 'Melee',
      'RANGED' => 'Ranged',
      'ALL' => 'All tiles',
      'NONE' => 'None',
      _ => position,
    };

String _statText(num? value, {String suffix = ''}) {
  if (value == null) return '-';
  final String text = value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);
  return '$text$suffix';
}
