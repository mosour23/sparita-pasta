import 'package:flutter/material.dart';

import '../models/restaurant_table.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// How a table looks on the map.
enum TableSpot {
  /// Can be picked.
  free,

  /// The customer's pick.
  selected,

  /// Booked by someone else at that time.
  taken,

  /// Too small for the party, or outside the family section asked for.
  unsuitable,

  /// Switched off by the admin (admin map only).
  off,
}

/// A branch's dining room as a grid of [RestaurantTable.mapColumns] columns.
/// The plan keeps the same left-to-right layout in Arabic, because it shows
/// a real room.
class TableMap extends StatelessWidget {
  const TableMap({
    super.key,
    required this.tables,
    required this.spotOf,
    required this.labelOf,
    this.onTableTap,
    this.onEmptyTap,
    this.emptyTapLabel,
    this.minRows = 1,
  });

  final List<RestaurantTable> tables;
  final TableSpot Function(RestaurantTable table) spotOf;

  /// Read aloud by screen readers, such as "Table 3, 4 seats, free".
  final String Function(RestaurantTable table) labelOf;
  final ValueChanged<RestaurantTable>? onTableTap;

  /// Admin only: tapping an empty place adds a table there.
  final void Function(int row, int column)? onEmptyTap;
  final String? emptyTapLabel;

  /// Rows shown even when no table sits in them.
  final int minRows;

  @override
  Widget build(BuildContext context) {
    final byPlace = {
      for (final table in tables) (table.row, table.column): table,
    };
    final lastRow = tables.fold<int>(
      -1,
      (last, table) => table.row > last ? table.row : last,
    );
    final rows = (lastRow + 1 < minRows ? minRows : lastRow + 1).clamp(
      1,
      RestaurantTable.mapRows,
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
        child: Column(
          children: [
            for (var row = 0; row < rows; row++)
              Row(
                children: [
                  for (
                    var column = 0;
                    column < RestaurantTable.mapColumns;
                    column++
                  )
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: byPlace[(row, column)] == null
                              ? _EmptyPlace(
                                  onTap: onEmptyTap == null
                                      ? null
                                      : () => onEmptyTap!(row, column),
                                  label: emptyTapLabel,
                                )
                              : _TableTile(
                                  table: byPlace[(row, column)]!,
                                  spot: spotOf(byPlace[(row, column)]!),
                                  label: labelOf(byPlace[(row, column)]!),
                                  onTap: onTableTap,
                                ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _TableTile extends StatelessWidget {
  const _TableTile({
    required this.table,
    required this.spot,
    required this.label,
    required this.onTap,
  });

  final RestaurantTable table;
  final TableSpot spot;
  final String label;
  final ValueChanged<RestaurantTable>? onTap;

  @override
  Widget build(BuildContext context) {
    final (Color fill, Color border, Color ink) = switch (spot) {
      TableSpot.free => (
        Colors.white,
        AppColors.success,
        AppColors.textPrimary,
      ),
      TableSpot.selected => (
        AppColors.primary,
        AppColors.primary,
        Colors.white,
      ),
      TableSpot.taken => (
        AppColors.outline,
        AppColors.outline,
        AppColors.textMuted,
      ),
      TableSpot.unsuitable => (
        AppColors.surfaceMuted,
        AppColors.outline,
        AppColors.textMuted,
      ),
      TableSpot.off => (
        AppColors.surfaceMuted,
        AppColors.textMuted,
        AppColors.textMuted,
      ),
    };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: border, width: spot == TableSpot.free ? 2 : 1),
    );
    return Semantics(
      button: onTap != null,
      selected: spot == TableSpot.selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: fill,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap == null ? null : () => onTap!(table),
          child: Padding(
            padding: const EdgeInsets.all(3),
            // Scales down rather than overflowing with large text.
            child: FittedBox(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${table.number}',
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      decoration: spot == TableSpot.taken
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        table.isFamily
                            ? Icons.family_restroom_rounded
                            : Icons.person_rounded,
                        size: 12,
                        color: ink,
                      ),
                      Text(
                        '${table.seats}',
                        style: TextStyle(color: ink, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyPlace extends StatelessWidget {
  const _EmptyPlace({required this.onTap, required this.label});

  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return const SizedBox.shrink();
    return Tooltip(
      message: label ?? '',
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.outline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: const Center(
            child: Icon(
              Icons.add_rounded,
              size: 16,
              color: AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// What each color on the map means.
class TableMapLegend extends StatelessWidget {
  const TableMapLegend({super.key, required this.entries});

  final List<(TableSpot, String)> entries;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.md,
    runSpacing: AppSpacing.xs,
    children: [
      for (final (spot, label) in entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: switch (spot) {
                  TableSpot.free => Colors.white,
                  TableSpot.selected => AppColors.primary,
                  TableSpot.taken => AppColors.outline,
                  TableSpot.unsuitable ||
                  TableSpot.off => AppColors.surfaceMuted,
                },
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: switch (spot) {
                    TableSpot.free => AppColors.success,
                    TableSpot.selected => AppColors.primary,
                    TableSpot.off => AppColors.textMuted,
                    _ => AppColors.outline,
                  },
                  width: spot == TableSpot.free ? 2 : 1,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        ),
    ],
  );
}
