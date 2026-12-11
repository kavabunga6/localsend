import 'package:flutter/material.dart';
import 'package:localsend_app/widget/nearby_transfer_surface.dart';

class SettingsGroup extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const SettingsGroup({required this.title, required this.icon, required this.children, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = nearbyAccent(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 21),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(1, 0, 0, 8),
            child: Semantics(
              header: true,
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(color: accent.withValues(alpha: .13), borderRadius: BorderRadius.circular(8)),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(icon, size: 17, color: accent),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index != 0) Divider(height: 1, indent: 14, endIndent: 14, color: scheme.outlineVariant),
                  child,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SettingsControl extends StatelessWidget {
  final String label;
  final Widget child;

  const SettingsControl({required this.label, required this.child, super.key});

  @override
  Widget build(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final stacked = constraints.maxWidth < 310 || scale > 1.4;
          final labelWidget = Text(label, style: textStyle);
          final input = Semantics(label: label, child: child);
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [labelWidget, const SizedBox(height: 5), input],
            );
          }
          return Row(
            children: [
              Expanded(child: labelWidget),
              const SizedBox(width: 12),
              SizedBox(width: (constraints.maxWidth * .42).clamp(150, 260).toDouble(), child: input),
            ],
          );
        },
      ),
    );
  }
}

class SettingsSwitch extends StatelessWidget {
  final String label;
  final String? description;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const SettingsSwitch({required this.label, this.description, required this.value, required this.onChanged, super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SwitchListTile.adaptive(
      value: value,
      onChanged: onChanged,
      activeThumbColor: Colors.white,
      activeTrackColor: theme.brightness == Brightness.dark ? const Color(0xff2869b9) : nearbyAccent(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 1),
      title: Text(label, style: theme.textTheme.bodyMedium),
      subtitle: description == null ? null : Text(description!, style: theme.textTheme.bodySmall),
    );
  }
}

class SettingsLink extends StatelessWidget {
  final String label;
  final String? value;
  final String? tooltipValue;
  final IconData icon;
  final VoidCallback onTap;

  const SettingsLink({
    required this.label,
    required this.onTap,
    this.value,
    this.tooltipValue,
    this.icon = Icons.chevron_right_rounded,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tile = ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      title: Text(label, style: theme.textTheme.bodyMedium),
      subtitle: value == null ? null : Text(value!, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
      trailing: Icon(icon, size: 20, color: nearbyAccent(context)),
      onTap: onTap,
    );
    return tooltipValue == null ? tile : Tooltip(message: tooltipValue!, excludeFromSemantics: true, child: tile);
  }
}
