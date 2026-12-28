import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/list_rows.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/worker_labels.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Every part of the profile, with a sign for what is still missing.
class SectionList extends StatelessWidget {
  const SectionList({
    required this.profile,
    required this.sections,
    required this.onOpen,
    super.key,
  });

  final WorkerProfile profile;
  final List<WorkerSection> sections;
  final ValueChanged<WorkerSection> onOpen;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return RowGroup(
      children: <Widget>[
        for (final WorkerSection section in sections)
          if (isSectionComplete(profile, section))
            AppRow(
              icon: section.icon,
              label: section.title(l10n),
              onTap: () => onOpen(section),
            )
          else
            AppRow(
              icon: section.icon,
              label: section.title(l10n),
              body: l10n.workerMissing,
              trailing: Icon(
                Icons.error_outline,
                color: context.palette.warningText,
              ),
              onTap: () => onOpen(section),
            ),
      ],
    );
  }
}
