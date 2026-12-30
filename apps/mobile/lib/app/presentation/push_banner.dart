import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/app/providers/notification_sync.dart';
import 'package:kaammitra_mobile/app/providers/push_banner_controller.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
import 'package:kaammitra_mobile/features/notifications/presentation/widgets/notification_look.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// How long a message lies on the open app.
const Duration bannerTime = Duration(seconds: 6);

/// Lies around all pages, so a message can appear above each of them.
class PushBannerLayer extends ConsumerWidget {
  const PushBannerLayer({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final PushMessage? message = ref.watch(pushBannerProvider);
    return Stack(
      children: <Widget>[
        Positioned.fill(child: child),
        if (message != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _Banner(
              key: ValueKey<String>(message.notificationId),
              message: message,
              onHide: () => ref.read(pushBannerProvider.notifier).hide(message),
              onOpen: () => ref.read(openMessageProvider)(message),
            ),
          ),
      ],
    );
  }
}

class _Banner extends StatefulWidget {
  const _Banner({
    required this.message,
    required this.onHide,
    required this.onOpen,
    super.key,
  });

  final PushMessage message;
  final VoidCallback onHide;
  final VoidCallback onOpen;

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    reverseDuration: const Duration(milliseconds: 220),
  );
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _slide,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  Timer? _end;

  @override
  void initState() {
    super.initState();
    unawaited(_slide.forward());
    _end = Timer(bannerTime, () => unawaited(_leave()));
  }

  @override
  void dispose() {
    _end?.cancel();
    _curve.dispose();
    _slide.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    _end?.cancel();
    await _slide.reverse();
    if (mounted) {
      widget.onHide();
    }
  }

  void _open() {
    widget.onHide();
    widget.onOpen();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = context.palette;
    final TextTheme text = Theme.of(context).textTheme;
    final PushMessage message = widget.message;
    final NotificationLook look = NotificationLook.of(message.kind, palette);
    final BorderRadius radius = BorderRadius.circular(AppRadius.card);

    return SlideTransition(
      position: _curve.drive(
        Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero),
      ),
      child: SafeArea(
        bottom: false,
        minimum: const EdgeInsets.all(AppSpacing.md),
        child: Dismissible(
          key: ValueKey<String>('banner ${message.notificationId}'),
          direction: DismissDirection.up,
          onDismissed: (_) => widget.onHide(),
          child: Semantics(
            liveRegion: true,
            container: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: palette.raisedShadow,
              ),
              child: Material(
                color: palette.sheet,
                shape: RoundedRectangleBorder(
                  borderRadius: radius,
                  side: BorderSide(color: palette.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _open,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.xs,
                      AppSpacing.md,
                    ),
                    child: Row(
                      children: <Widget>[
                        IconBadge(
                          icon: look.icon,
                          size: 44,
                          color: look.color,
                          background: look.background,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                message.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (message.body.isNotEmpty)
                                Text(
                                  message.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodyMedium?.copyWith(
                                    color: palette.inkMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        // Not a tooltip: this lies outside the pages, where
                        // there is no place for one.
                        Semantics(
                          button: true,
                          label: l10n.actionClose,
                          excludeSemantics: true,
                          onTap: () => unawaited(_leave()),
                          child: InkResponse(
                            onTap: () => unawaited(_leave()),
                            child: SizedBox.square(
                              dimension: AppSizes.minTouch,
                              child: Icon(
                                Icons.close,
                                size: 20,
                                color: palette.inkMuted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
