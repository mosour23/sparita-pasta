import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/rating_service.dart';
import '../data/supabase_config.dart';
import '../l10n/app_localizations.dart';
import '../models/dish_rating.dart';
import '../providers/catalog_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/food_item_image.dart';
import '../widgets/section_header.dart';

/// Customers rate the dishes from their completed orders (1 to 5 stars and
/// an optional comment). Other customers see each dish's average stars on
/// the menu; only the restaurant reads comments.
class RateDishesScreen extends StatefulWidget {
  const RateDishesScreen({super.key, this.service});

  /// Defaults to [SupabaseConfig.ratingService].
  final RatingService? service;

  @override
  State<RateDishesScreen> createState() => _RateDishesScreenState();
}

class _RateDishesScreenState extends State<RateDishesScreen> {
  late final RatingService _service =
      widget.service ?? SupabaseConfig.ratingService;
  late Future<List<RateableDish>> _future = _service.dishesToRate();

  void _reload() {
    setState(() {
      _future = _service.dishesToRate();
    });
  }

  Future<void> _rate(RateableDish dish) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => RateDishSheet(dish: dish, service: _service),
    );
    if (saved != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.text('Thanks! Your rating was saved.')),
      ),
    );
    _reload();
    await context.read<CatalogProvider>().refreshRatings();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.text('Rate your dishes'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: FutureBuilder<List<RateableDish>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                final error = snapshot.error;
                return Center(
                  child: StatusMessage(
                    icon: Icons.wifi_off_rounded,
                    title: l10n.text('Could not load your dishes'),
                    message: l10n.text(
                      error is RatingSubmissionException
                          ? error.message
                          : ratingErrorMessage(error ?? ''),
                    ),
                    actionLabel: l10n.text('Try again'),
                    actionIcon: Icons.refresh_rounded,
                    onAction: _reload,
                  ),
                );
              }
              final dishes = snapshot.data ?? const <RateableDish>[];
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.xl,
                ),
                children: [
                  if (_service.isDemo) ...[
                    _DemoNotice(),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  Text(
                    l10n.text(
                      'Rate the dishes from your completed orders. Other customers see each dish\'s average stars. Only the restaurant reads your comment.',
                    ),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (dishes.isEmpty)
                    StatusMessage(
                      icon: Icons.star_outline_rounded,
                      title: l10n.text('No dishes to rate yet'),
                      message: l10n.text(
                        _service.isDemo
                            ? 'Place a demo order, then come back here to rate its dishes.'
                            : 'When the restaurant completes one of your orders, its dishes appear here so you can rate them.',
                      ),
                    )
                  else
                    for (final dish in dishes)
                      _DishRow(dish: dish, onRate: () => _rate(dish)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            context.l10n.text(
              'Demo mode: ratings stay on this phone and are not sent to the restaurant.',
            ),
          ),
        ),
      ],
    ),
  );
}

class _DishRow extends StatelessWidget {
  const _DishRow({required this.dish, required this.onRate});

  final RateableDish dish;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final image = dish.imageUrl ?? '';
    final isAsset = image.startsWith('assets/');
    return Card(
      child: InkWell(
        onTap: onRate,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                child: FoodItemImage(
                  assetPath: isAsset ? image : '',
                  networkUrl: isAsset ? null : image,
                  width: 56,
                  height: 56,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.text(dish.localizedName(l10n.isArabic)),
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    if (dish.isRated)
                      StarRow(stars: dish.myStars!, size: 18)
                    else
                      Text(
                        l10n.text('Not rated yet'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              TextButton(
                onPressed: onRate,
                child: Text(l10n.text(dish.isRated ? 'Change' : 'Rate')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Read-only stars, for example ★★★★☆ for 4.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 16});

  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.starsLabel(stars),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            i <= stars ? Icons.star_rounded : Icons.star_border_rounded,
            size: size,
            color: AppColors.warning,
          ),
      ],
    ),
  );
}

/// Bottom sheet where the customer picks stars and writes a comment.
/// Closes with true once the rating is saved.
class RateDishSheet extends StatefulWidget {
  const RateDishSheet({super.key, required this.dish, required this.service});

  final RateableDish dish;
  final RatingService service;

  @override
  State<RateDishSheet> createState() => _RateDishSheetState();
}

class _RateDishSheetState extends State<RateDishSheet> {
  late int _stars = widget.dish.myStars ?? 0;
  late final TextEditingController _comment = TextEditingController(
    text: widget.dish.myComment,
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final problem = ratingInputProblem(_stars, _comment.text);
    if (problem != null) {
      setState(() {
        _error = problem;
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.rateDish(
        widget.dish.menuItemId,
        _stars,
        comment: _comment.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on RatingSubmissionException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = ratingErrorMessage(Object());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.text(widget.dish.localizedName(l10n.isArabic)),
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(l10n.text('How was it?'), style: textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    key: ValueKey('rate_star_$i'),
                    tooltip: l10n.starsLabel(i),
                    iconSize: 40,
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                            _stars = i;
                            _error = null;
                          }),
                    icon: Icon(
                      i <= _stars
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: AppColors.warning,
                    ),
                  ),
              ],
            ),
            Text(
              _stars == 0 ? l10n.text('Tap a star') : l10n.starsLabel(_stars),
              textAlign: TextAlign.center,
              style: textTheme.labelLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _comment,
              enabled: !_saving,
              maxLength: maxRatingCommentLength,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: l10n.text('Comment (optional)'),
                helperText: l10n.text('Only the restaurant sees your comment.'),
                helperMaxLines: 2,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                l10n.text(_error!),
                style: textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: _saving || _stars == 0 ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(l10n.text('Save rating')),
            ),
          ],
        ),
      ),
    );
  }
}
