import 'package:flutter/material.dart';
import 'package:sagahelper/components/stored_image.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/models/account/account_profile.dart';
import 'package:sagahelper/models/config/local_data_manager.dart';

class AccountProfileHeader extends StatelessWidget {
  const AccountProfileHeader({super.key, required this.profile});

  final AccountProfile profile;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final bool hasSecretary = profile.secretary.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
      child: Row(
        children: <Widget>[
          ClipOval(
            child: SizedBox(
              width: 56,
              height: 56,
              child: hasSecretary
                  ? StoredCustomImage(
                      filename: operatorAvatarCacheFilename(profile.secretary),
                      type: CacheType.operatorAvatar,
                      imageUrl: operatorAvatarUrl(profile.secretary),
                      fit: BoxFit.cover,
                    )
                  : Icon(Icons.account_circle, size: 56, color: colors.primary),
            ),
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${profile.nickName}${profile.nickNumber.isEmpty ? '' : '#${profile.nickNumber}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                Text(
                  'Level ${profile.level} · ${profile.serverName}',
                  style: TextStyle(color: colors.outline, fontSize: 12.0),
                ),
                if (profile.resume.isNotEmpty)
                  Text(
                    profile.resume,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.outline, fontSize: 12.0),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
