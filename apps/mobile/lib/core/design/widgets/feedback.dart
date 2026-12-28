import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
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
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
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
    title: Text(title),
    content: SingleChildScrollView(child: Text(body)),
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
  const SheetOption({
    required this.value,
    required this.label,
    this.body,
    this.icon,
  });

  final T value;
  final String label;
  final String? body;
  final IconData? icon;
}

/// Lets a person pick one item, such as a reason or a time. Returns null when
/// it is closed without a choice. [selected] is marked with a tick.
Future<T?> showOptionSheet<T>(
  BuildContext context, {
  required String title,
  required List<SheetOption<T>> options,
  T? selected,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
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
                  style: IconButton.styleFrom(
                    backgroundColor: context.palette.canvas,
                  ),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: AppLocalizations.of(context).actionClose,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.screen),
              child: Column(
                children: <Widget>[
                  for (final SheetOption<T> option in options)
                    _OptionRow<T>(
                      option: option,
                      isSelected: option.value == selected,
                    ),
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
  const _OptionRow({required this.option, required this.isSelected});

  final SheetOption<T> option;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String? body = option.body;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          color: isSelected ? colors.primaryContainer : context.palette.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.input),
            side: BorderSide(
              color: isSelected ? colors.primary : context.palette.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(option.value),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screen,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: <Widget>[
                    if (option.icon != null) ...<Widget>[
                      Icon(option.icon, size: 22, color: colors.primary),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            option.label,
                            style: text.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: isSelected ? colors.primary : null,
                            ),
                          ),
                          if (body != null)
                            Text(
                              body,
                              style: text.bodyMedium?.copyWith(
                                color: context.palette.inkMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Icon(
                      isSelected ? Icons.check_circle : Icons.chevron_right,
                      size: 22,
                      color: isSelected
                          ? colors.primary
                          : context.palette.inputBorder,
                    ),
                  ],
                ),
              ),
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
    ..showSnackBar(SnackBar(content: Text(message)));
}
