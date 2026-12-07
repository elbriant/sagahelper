import 'package:flutter/material.dart';
import 'package:sagahelper/components/operator_info_page/operator_container.dart'
    show rarityColors;
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';
import 'package:sagahelper/models/items/game_item.dart';

/// Chip de un material: icono, cantidad y nombre.
///
/// Si el item no está en la tabla (o la tabla aún no se ha descargado) se
/// muestra el id con el icono de reserva.
class MaterialChip extends StatelessWidget {
  const MaterialChip({
    super.key,
    required this.count,
    required this.itemId,
    this.item,
  });

  final int count;

  /// Id del item en el gamedata (se muestra si no hay ficha del item).
  final String itemId;

  final GameItem? item;

  @override
  Widget build(BuildContext context) {
    final GameItem? current = item;
    final String? iconId = current?.iconId;
    final Color color = current == null
        ? Theme.of(context).colorScheme.outline
        : rarityColors[current.rarity];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 4.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: color.withAlpha(140)),
        color: color.withAlpha(25),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 26,
            height: 26,
            child: iconId == null
                // Solo sin icono: el de reserva debajo de la imagen se veía a
                // través de los márgenes transparentes del PNG.
                ? Icon(Icons.inventory_2_outlined, size: 18, color: color)
                : StoredCustomImage(
                    key: ValueKey('mat-$iconId'),
                    filename: '$iconId.png',
                    type: CacheType.itemIcon,
                    imageUrl: itemIconUrl(iconId),
                    fit: BoxFit.contain,
                    placeholder:
                        const AssetImage('assets/placeholders/avatar.png'),
                    placeholderColor: Colors.transparent,
                    placeholderColorBlendMode: BlendMode.modulate,
                    placeholderOnError: false,
                  ),
          ),
          const SizedBox(width: 6.0),
          Text(
            '×$count',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 4.0),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(
              current?.name ?? itemId,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
