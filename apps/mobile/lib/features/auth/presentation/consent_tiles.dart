import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// A checkbox with its sentence. The whole row can be tapped.
class ConsentTile extends StatelessWidget {
  const ConsentTile({
    required this.label,
    required this.isChecked,
    required this.onChanged,
    super.key,
  });

  final String label;
  final bool isChecked;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: isChecked,
      onChanged: onChanged == null
          ? null
          : (bool? value) => onChanged!(value ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: Theme.of(context).textTheme.bodyLarge),
    );
  }
}

/// Opens the full texts. They must be readable before anyone agrees.
class NoticeLinks extends StatelessWidget {
  const NoticeLinks({required this.onOpenNotice, super.key});

  /// Receives `privacy` or `terms`.
  final ValueChanged<String> onOpenNotice;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      children: <Widget>[
        AppButton(
          label: l10n.legalPrivacy,
          kind: AppButtonKind.secondary,
          icon: Icons.lock_outline,
          onPressed: () => onOpenNotice('privacy'),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: l10n.legalTerms,
          kind: AppButtonKind.secondary,
          icon: Icons.description_outlined,
          onPressed: () => onOpenNotice('terms'),
        ),
      ],
    );
  }
}
