import 'package:flutter/material.dart';
import 'package:sagahelper/components/operator_info_page/operator_container.dart'
    show rarityColors;
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/models/account/account_player.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';

class AccountPlayerProfileSheet extends StatelessWidget {
  const AccountPlayerProfileSheet({
    super.key,
    required this.player,
    required this.operatorNames,
  });

  final AccountPlayer player;
  final Map<String, String> operatorNames;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                ClipOval(
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: player.secretary.isEmpty
                        ? Icon(
                            Icons.account_circle,
                            size: 56,
                            color: colors.primary,
                          )
                        : StoredCustomImage(
                            filename:
                                operatorAvatarCacheFilename(player.secretary),
                            type: CacheType.operatorAvatar,
                            imageUrl: operatorAvatarUrl(player.secretary),
                            fit: BoxFit.cover,
                          ),
                  ),
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${player.nickName}${player.nickNumber.isEmpty ? '' : '#${player.nickNumber}'}',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      Text(
                        'Level ${player.level} · ${player.charCnt} operators',
                        style: TextStyle(color: colors.outline),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (player.resume.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12.0),
              Text(player.resume),
            ],
            const SizedBox(height: 12.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 6.0,
              children: <Widget>[
                Chip(label: Text('UID ${player.uid}')),
                if (player.mainStageProgress.isNotEmpty)
                  Chip(label: Text(player.mainStageProgress)),
                if (player.lastOnlineTime != null)
                  Chip(
                    label: Text(
                      'Last online ${_date(player.lastOnlineTime!)}',
                    ),
                  ),
              ],
            ),
            if (player.assistCharList.isNotEmpty) ...<Widget>[
              const SizedBox(height: 16.0),
              Text(
                'Support operators',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8.0),
              for (final AccountPlayerAssist assist in player.assistCharList)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ClipOval(
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: StoredCustomImage(
                        filename: operatorAvatarCacheFilename(assist.charId),
                        type: CacheType.operatorAvatar,
                        imageUrl: operatorAvatarUrl(assist.charId),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  title: Text(operatorNames[assist.charId] ?? assist.charId),
                  subtitle: Text(
                    'E${assist.elite} Lv${assist.level} · '
                    '${assist.mainSkillLvl} skill'
                    '${assist.potential > 0 ? ' · Pot ${assist.potential + 1}' : ''}',
                  ),
                  trailing: Text(
                    '${assist.skills.length} skills',
                    style: TextStyle(color: rarityColors[6]),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _date(DateTime value) {
    final DateTime local = value.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }
}
