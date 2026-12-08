import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/utils/currency_formatter.dart';
import 'app_status_indicator.dart';

/// Kartu produk reusable untuk halaman Produk dan Grid Kasir.
class AppProductCard extends StatelessWidget {
  const AppProductCard({
    super.key,
    required this.name,
    required this.sellingPrice,
    required this.unit,
    this.imagePath,
    this.categoryName,
    this.stockLabel,
    this.isAvailable = true,
    this.onTap,
    this.cartQuantity = 0,
    this.onIncrement,
    this.onDecrement,
  });

  final String name;
  final int sellingPrice;
  final String unit;
  final String? imagePath;
  final String? categoryName;
  final String? stockLabel;
  final bool isAvailable;
  final VoidCallback? onTap;
  final int cartQuantity;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasImage = imagePath != null && imagePath!.trim().isNotEmpty;
    final isSelected = cartQuantity > 0;
    final showStepper = onIncrement != null || onDecrement != null;

    Widget buildPlaceholder() {
      return Container(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        alignment: Alignment.center,
        child: Icon(
          Icons.fastfood_outlined,
          size: 36,
          color: colorScheme.primary.withValues(alpha: 0.75),
        ),
      );
    }

    final badgeWidget = !isAvailable
        ? const AppStatusIndicator(label: 'Habis', tone: AppStatusTone.error)
        : (stockLabel != null
              ? AppStatusIndicator(label: stockLabel!, tone: AppStatusTone.info)
              : null);

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: isSelected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.primary, width: 1.8),
            )
          : null,
      child: InkWell(
        onTap: isAvailable ? onTap : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 116,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (hasImage)
                    Image.file(
                      File(imagePath!),
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      width: double.infinity,
                      height: 116,
                      errorBuilder: (_, _, _) => buildPlaceholder(),
                    )
                  else
                    buildPlaceholder(),
                  if (badgeWidget != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colorScheme.surface.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: badgeWidget,
                      ),
                    ),
                ],
              ),
            ),
            Divider(
              height: 1,
              thickness: 0.6,
              color: colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (categoryName != null &&
                      categoryName!.isNotEmpty) ...<Widget>[
                    Text(
                      categoryName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(height: 1.2),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          CurrencyFormatter.format(sellingPrice),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '/ $unit',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  if (showStepper) ...<Widget>[
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 32,
                      width: double.infinity,
                      child: isSelected
                          ? Container(
                              decoration: BoxDecoration(
                                color: colorScheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: colorScheme.primary.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  SizedBox(
                                    width: 34,
                                    height: 32,
                                    child: Tooltip(
                                      message: 'Kurangi $name',
                                      child: Material(
                                        type: MaterialType.transparency,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          onTap: onDecrement,
                                          child: Center(
                                            child: Icon(
                                              Icons.remove,
                                              size: 17,
                                              color: colorScheme.primary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Center(
                                      child: Text(
                                        '$cartQuantity',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              color: colorScheme.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 34,
                                    height: 32,
                                    child: Tooltip(
                                      message: 'Tambah $name',
                                      child: Material(
                                        color: isAvailable
                                            ? colorScheme.primary
                                            : colorScheme
                                                  .surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(8),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          onTap: isAvailable
                                              ? onIncrement
                                              : null,
                                          child: Center(
                                            child: Icon(
                                              Icons.add,
                                              size: 17,
                                              color: isAvailable
                                                  ? colorScheme.onPrimary
                                                  : colorScheme
                                                        .onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Material(
                              color: isAvailable
                                  ? colorScheme.primary.withValues(alpha: 0.08)
                                  : colorScheme.surfaceContainerHighest
                                        .withValues(alpha: 0.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: BorderSide(
                                  color: isAvailable
                                      ? colorScheme.primary.withValues(
                                          alpha: 0.25,
                                        )
                                      : colorScheme.outlineVariant.withValues(
                                          alpha: 0.5,
                                        ),
                                ),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: isAvailable ? onIncrement : null,
                                child: Center(
                                  child: isAvailable
                                      ? Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(
                                              Icons.add,
                                              size: 15,
                                              color: colorScheme.primary,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Tambah',
                                              style: theme.textTheme.labelMedium
                                                  ?.copyWith(
                                                    color: colorScheme.primary,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ],
                                        )
                                      : Text(
                                          'Habis',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                ),
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
