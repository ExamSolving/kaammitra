import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/services/connection_service.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Lies around the whole app. A bar slides in from the top while there is no
/// internet and says for a moment when it is back. It moves the page down and
/// covers nothing, so saved information stays usable.
class ConnectionFrame extends ConsumerStatefulWidget {
  const ConnectionFrame({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<ConnectionFrame> createState() => _ConnectionFrameState();
}

class _ConnectionFrameState extends ConsumerState<ConnectionFrame>
    with SingleTickerProviderStateMixin {
  static const Duration _goodNewsTime = Duration(seconds: 3);

  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final CurvedAnimation _shown = CurvedAnimation(
    parent: _slide,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  Timer? _hide;
  bool _isOnline = true;

  void _change(bool isOnline) {
    _hide?.cancel();
    setState(() => _isOnline = isOnline);
    if (isOnline) {
      _hide = Timer(_goodNewsTime, () => unawaited(_slide.reverse()));
    } else {
      unawaited(_slide.forward());
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    _shown.dispose();
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      isOnlineProvider,
      (bool? before, bool isOnline) => _change(isOnline),
    );
    final MediaQueryData media = MediaQuery.of(context);
    return AnimatedBuilder(
      animation: _shown,
      builder: (BuildContext context, Widget? child) {
        final double shown = _shown.value;
        return Column(
          children: <Widget>[
            if (shown > 0)
              ClipRect(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  heightFactor: shown,
                  child: _Bar(isOnline: _isOnline),
                ),
              ),
            Expanded(
              // A key keeps the page alive when the bar comes and goes.
              key: const ValueKey<String>('page'),
              // The bar already keeps clear of the status bar.
              child: MediaQuery(
                data: media.copyWith(
                  padding: media.padding.copyWith(
                    top: media.padding.top * (1 - shown),
                  ),
                  viewPadding: media.viewPadding.copyWith(
                    top: media.viewPadding.top * (1 - shown),
                  ),
                ),
                child: child!,
              ),
            ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.isOnline});

  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    // The same green in both themes, because the words are white.
    final Color background = isOnline
        ? AppPalette.light.success
        : context.palette.notice;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light status bar symbols: the bar is dark in both themes.
      value: SystemUiOverlayStyle.light,
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Material(
          color: background,
          shape: isOnline
              ? null
              : const Border(
                  bottom: BorderSide(color: AppColors.amber, width: 2),
                ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.onBrand.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isOnline ? Icons.wifi : Icons.wifi_off,
                      size: 20,
                      color: isOnline ? AppColors.onBrand : AppColors.amber,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          isOnline ? l10n.onlineTitle : l10n.offlineTitle,
                          style: text.labelLarge?.copyWith(
                            color: AppColors.onBrand,
                          ),
                        ),
                        Text(
                          isOnline ? l10n.onlineBody : l10n.offlineBanner,
                          style: text.bodyMedium?.copyWith(
                            color: AppColors.onNavyMuted,
                          ),
                        ),
                      ],
                    ),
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
