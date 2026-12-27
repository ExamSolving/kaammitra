import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const int _all = 5;

class Stars extends StatelessWidget {
  const Stars({required this.count, this.size = 18, super.key});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: AppLocalizations.of(context).starsOf(count),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int star = 1; star <= _all; star++)
          Icon(
            star <= count ? Icons.star_rounded : Icons.star_border_rounded,
            size: size,
            color: AppColors.amber,
          ),
      ],
    ),
  );
}

/// Five large stars to tap.
class StarPicker extends StatelessWidget {
  const StarPicker({required this.count, required this.onChanged, super.key});

  /// 0 when nothing is chosen yet.
  final int count;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int star = 1; star <= _all; star++)
          IconButton(
            tooltip: l10n.starsOf(star),
            isSelected: star == count,
            iconSize: 40,
            // Five of them fit on the smallest phones.
            padding: const EdgeInsets.all(AppSpacing.xs),
            icon: Icon(
              star <= count ? Icons.star_rounded : Icons.star_border_rounded,
              color: AppColors.amber,
            ),
            onPressed: () => onChanged(star),
          ),
      ],
    );
  }
}
