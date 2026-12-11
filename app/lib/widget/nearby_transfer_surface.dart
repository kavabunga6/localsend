import 'package:flutter/material.dart';
import 'package:localsend_app/gen/strings.g.dart';
import 'package:localsend_app/util/device_type_ext.dart';
import 'package:localsend_isolates/model/device.dart';

/// Local accent for discovery and navigation; keeps configured contrast and brightness.
Color nearbyAccent(BuildContext context) => Theme.of(context).brightness == Brightness.dark ? const Color(0xff91bdff) : const Color(0xff195eb9);

class NearbySignal extends StatelessWidget {
  final bool active;
  final IconData icon;
  final double size;

  const NearbySignal({required this.active, required this.icon, this.size = 132, super.key});

  @override
  Widget build(BuildContext context) {
    final color = active ? nearbyAccent(context) : Theme.of(context).colorScheme.onSurfaceVariant;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (final (diameter, opacity) in [(1.0, .13), (.78, .23), (.56, .33)])
              Container(
                width: size * diameter,
                height: size * diameter,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: opacity)),
                  color: color.withValues(alpha: .025),
                ),
              ),
            Container(
              width: size * .4,
              height: size * .4,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .11)),
              child: Icon(icon, size: size * .22, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class NearbyDeviceCard extends StatelessWidget {
  final Device device;
  final String? nameOverride;
  final bool favorite;
  final VoidCallback onOpen;
  final VoidCallback onDetails;

  const NearbyDeviceCard({
    required this.device,
    required this.onOpen,
    required this.onDetails,
    this.nameOverride,
    this.favorite = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = nearbyAccent(context);
    final title = nameOverride ?? device.alias;
    final subtitle = device.deviceModel;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Material(
        color: scheme.surface,
        child: Stack(
          children: [
            InkWell(
              onTap: onOpen,
              hoverColor: accent.withValues(alpha: .09),
              focusColor: accent.withValues(alpha: .15),
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 21, 12, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ExcludeSemantics(
                        child: SizedBox.square(
                          dimension: 48,
                          child: DecoratedBox(
                            decoration: BoxDecoration(shape: BoxShape.circle, color: accent.withValues(alpha: .13)),
                            child: Icon(device.deviceType.icon, color: accent, size: 23),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Tooltip(
                        message: title,
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (subtitle != null && subtitle != title) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: 0,
              end: 0,
              child: IconButton(
                tooltip: t.deviceDetailsPage.title,
                onPressed: onDetails,
                icon: const Icon(Icons.info_outline, size: 18),
              ),
            ),
            if (favorite)
              PositionedDirectional(
                top: 14,
                start: 13,
                child: Tooltip(
                  message: t.dialogs.favoriteDialog.title,
                  child: Icon(Icons.star_rounded, size: 17, color: accent),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
