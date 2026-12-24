import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Asks before an action that is hard to undo. The title says what will
/// happen and [confirmLabel] names the action.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool isDestructive = false,
}) async {
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(title, style: Theme.of(context).textTheme.titleLarge),
      content: SingleChildScrollView(
        child: Text(body, style: Theme.of(context).textTheme.bodyLarge),
      ),
      actions: <Widget>[
        AppButton(
          label: AppLocalizations.of(context).actionBack,
          kind: AppButtonKind.text,
          isExpanded: false,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: confirmLabel,
          kind: isDestructive
              ? AppButtonKind.destructive
              : AppButtonKind.primary,
          isExpanded: false,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Explains something in a few sentences.
Future<void> showInfoDialog(
  BuildContext context, {
  required String title,
  required String body,
}) => showDialog<void>(
  context: context,
  builder: (BuildContext context) => AlertDialog(
    backgroundColor: AppColors.surface,
    title: Text(title, style: Theme.of(context).textTheme.titleLarge),
    content: SingleChildScrollView(
      child: Text(body, style: Theme.of(context).textTheme.bodyLarge),
    ),
    actions: <Widget>[
      AppButton(
        label: AppLocalizations.of(context).actionClose,
        kind: AppButtonKind.text,
        isExpanded: false,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  ),
);

class SheetOption<T> {
  const SheetOption({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Lets a person pick one item, such as a reason or a time. Returns null when
/// it is closed without a choice.
Future<T?> showOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<SheetOption<T>> options,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
    ),
    builder: (BuildContext context) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.screen,
              right: AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: AppLocalizations.of(context).actionClose,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Column(
                children: <Widget>[
                  for (final SheetOption<T> option in options)
                    _OptionRow<T>(option: option),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _OptionRow<T> extends StatelessWidget {
  const _OptionRow({required this.option});

  final SheetOption<T> option;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(option.value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.minTouch),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screen,
              vertical: AppSpacing.md,
            ),
            child: Row(
              children: <Widget>[
                if (option.icon != null) ...<Widget>[
                  Icon(option.icon, color: AppColors.inkMuted),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Text(
                    option.label,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Confirms a small result. It replaces any message already on screen.
void showNotice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        content: Text(
          message,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.surface),
        ),
      ),
    );
}
