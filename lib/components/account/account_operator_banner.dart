import 'package:flutter/material.dart';
import 'package:sagahelper/core/materials/material_costs.dart';
import 'package:sagahelper/models/account/account_operator.dart';
import 'package:sagahelper/models/operator.dart';

class AccountOperatorBanner extends StatefulWidget {
  const AccountOperatorBanner({
    super.key,
    required this.progress,
    required this.operator,
    this.moduleLabels = const <String>[],
  });

  final AccountOperatorProgress? progress;
  final Operator operator;
  final List<String> moduleLabels;

  @override
  State<AccountOperatorBanner> createState() => _AccountOperatorBannerState();
}

class _AccountOperatorBannerState extends State<AccountOperatorBanner> {
  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  bool _visible = true;

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final AccountOperatorProgress? value = widget.progress;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color foreground =
        value == null ? colors.onSurface : colors.onPrimaryContainer;
    final List<Widget> facts = value == null ? <Widget>[] : _facts(value);

    return Semantics(
      container: true,
      label: 'Account progress for ${widget.operator.name}',
      child: Container(
        margin: const EdgeInsets.only(bottom: 16.0),
        padding: const EdgeInsets.fromLTRB(14.0, 12.0, 8.0, 12.0),
        decoration: BoxDecoration(
          color: value == null
              ? colors.surfaceContainerHighest
              : colors.primaryContainer,
          borderRadius: BorderRadius.circular(16.0),
          border: Border.all(
            color: value == null
                ? colors.outlineVariant
                : colors.primary.withValues(alpha: 0.35),
            width: 1.2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 38.0,
                  height: 38.0,
                  decoration: BoxDecoration(
                    color: colors.surface.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    value == null
                        ? Icons.person_off_outlined
                        : Icons.account_circle_outlined,
                    color: colors.primary,
                    size: 22.0,
                  ),
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (value == null) ...<Widget>[
                        Text(
                          'Not owned',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: foreground,
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        Text(
                          'Plan this operator from E0 Lv1. Material costs compare with your inventory.',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: foreground.withValues(alpha: 0.8),
                                  ),
                        ),
                      ] else ...<Widget>[
                        Text(
                          'ACCOUNT',
                          style: TextStyle(
                            color: foreground.withValues(alpha: 0.7),
                            fontSize: 10.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          'E${value.elite} · Lv ${value.level}',
                          style: TextStyle(
                            color: foreground,
                            fontSize: 17.0,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Dismiss',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _visible = false),
                  icon: Icon(
                    Icons.close,
                    size: 18.0,
                    color: colors.primary,
                  ),
                ),
              ],
            ),
            if (facts.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10.0),
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: facts,
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _facts(AccountOperatorProgress value) {
    final List<int> skills = value.skillLevels;
    return <Widget>[
      _AccountFact(
        icon: Icons.hexagon_outlined,
        label: 'Potential',
        value: 'P${value.potential + 1}',
      ),
      if (value.trustPercent != null)
        _AccountFact(
          icon: Icons.favorite_border,
          label: 'Trust',
          value: '${value.trustPercent}%',
        ),
      if (value.favorPoint > 0)
        _AccountFact(
          icon: Icons.favorite_outline,
          label: 'Trust points',
          value: '${value.favorPoint}',
        ),
      if (skills.isNotEmpty)
        _AccountFact(
          icon: Icons.military_tech_outlined,
          label: 'Skills',
          value: skills.map(skillLevelLabel).join(' · '),
        ),
      if (widget.moduleLabels.isNotEmpty)
        _AccountFact(
          icon: Icons.extension_outlined,
          label: widget.moduleLabels.length == 1 ? 'Module' : 'Modules',
          value: widget.moduleLabels.join(' · '),
        ),
      if (_equippedOutfit(value.skin) case final String outfit)
        _AccountFact(
          icon: Icons.checkroom_outlined,
          label: 'Outfit',
          value: outfit,
        ),
      if (value.obtainedAt != null)
        _AccountFact(
          icon: Icons.event_outlined,
          label: 'Obtained',
          value: _formatDate(value.obtainedAt!.toLocal()),
        ),
    ];
  }

  String _formatDate(DateTime date) =>
      '${date.day} ${_months[date.month - 1]} ${date.year}';

  String? _equippedOutfit(String skinId) {
    if (skinId.isEmpty) return null;
    for (final Map<String, dynamic> skin in widget.operator.skinsList) {
      if (skin['skinId'] != skinId) continue;
      final Object? display = skin['displaySkin'];
      if (display is! Map) return null;
      final String name = '${display['skinName'] ?? ''}'.trim();
      return name.isEmpty ? null : name;
    }
    return null;
  }
}

class _AccountFact extends StatelessWidget {
  const _AccountFact({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color foreground = colors.onPrimaryContainer;
    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width - 64.0,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 6.0),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14.0, color: colors.primary),
          const SizedBox(width: 5.0),
          Text(
            label,
            style: TextStyle(
              color: foreground.withValues(alpha: 0.7),
              fontSize: 11.0,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 6.0),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 12.0,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
