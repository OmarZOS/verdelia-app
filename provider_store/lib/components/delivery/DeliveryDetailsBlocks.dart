import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';

/// Key/value list. Collapses empty labels so blocks that render
/// optional fields stay compact when data is sparse. Copyable rows
/// copy the value on long-press.
///
/// Layout: label column is 40% of the available width, value column
/// gets the rest. Both are single-line-ellipsis on the label and
/// multi-line on the value, so the row height grows with the value
/// rather than overflowing horizontally.
class InfoList extends StatelessWidget {
  final List<(String, String)> rows;
  const InfoList({required this.rows});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    final visible =
        rows.where((r) => r.$2.trim().isNotEmpty).toList(growable: false);
    if (visible.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        // Label takes at most 40% of the row, capped so it doesn't get
        // absurd on tablets.
        final labelWidth = (constraints.maxWidth * 0.4).clamp(80.0, 160.0);

        return Column(
          children: [
            for (final row in visible)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: labelWidth,
                      child: Text(
                        row.$1,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: cs.onSurfaceVariant),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: GestureDetector(
                        onLongPress: () {
                          Clipboard.setData(ClipboardData(text: row.$2));
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(
                              content:
                                  Text(l10n.deliveryDetailCopiedToClipboard),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              margin: const EdgeInsets.all(12),
                            ));
                        },
                        child: Text(
                          row.$2,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: cs.onSurface,
                          ),
                          softWrap: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
