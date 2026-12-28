import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/service_look.dart';
import 'package:material_ui/material_ui.dart';

/// A kind of work on the home page: its sign in the upper left corner, its
/// name in the middle, on a soft wash of its own colour. The row around it
/// gives the height, so that cards beside each other are equally high.
class ServiceTile extends StatelessWidget {
  const ServiceTile({
    required this.service,
    required this.onTap,
    this.isWide = false,
    super.key,
  });

  static const double minHeight = 136;
  static const double _wideHeight = 78;
  static const double _signSize = 46;

  final ServiceCategory service;
  final VoidCallback onTap;

  /// A card as wide as the page is low: sign and name share one line.
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final String language = Localizations.localeOf(context).languageCode;
    final ServiceLook look = ServiceLook.of(service.iconKey, context.palette);
    final Widget name = Text(
      service.name.resolve(language),
      textAlign: TextAlign.center,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(color: context.palette.ink),
    );
    return Semantics(
      button: true,
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        borderColor: Color.lerp(look.background, look.color, 0.12)!,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[look.background, context.palette.surface],
            ),
          ),
          child: Stack(
            children: <Widget>[
              // The same sign, large and faint, gives the card depth.
              Positioned(
                right: -14,
                top: -14,
                child: Icon(
                  look.icon,
                  size: 88,
                  color: look.color.withValues(alpha: 0.07),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: isWide ? _wideHeight : minHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: isWide
                      ? Row(
                          children: <Widget>[
                            _Sign(look: look),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: name),
                            // Keeps the name in the middle of the card.
                            const SizedBox(width: _signSize + AppSpacing.sm),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Align(
                              alignment: Alignment.topLeft,
                              child: _Sign(look: look),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Expanded(child: Center(child: name)),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sign extends StatelessWidget {
  const _Sign({required this.look});

  final ServiceLook look;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.input),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: look.sign,
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: look.sign.last.withValues(alpha: 0.28),
          blurRadius: 12,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: SizedBox.square(
      dimension: ServiceTile._signSize,
      child: Icon(look.icon, size: 26, color: look.onSign),
    ),
  );
}
