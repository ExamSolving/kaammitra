import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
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
    final TextTheme text = Theme.of(context).textTheme;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          for (final (int index, WorkerSection section)
              in sections.indexed) ...<Widget>[
            if (index > 0) const Divider(height: 1, color: AppColors.border),
            ListTile(
              minTileHeight: 56,
              leading: Icon(section.icon, color: AppColors.inkMuted),
              title: Text(section.title(l10n), style: text.bodyLarge),
              subtitle: isSectionComplete(profile, section)
                  ? null
                  : Text(
                      l10n.workerMissing,
                      style: text.bodyMedium?.copyWith(
                        color: AppColors.warningText,
                      ),
                    ),
              trailing: const Icon(
                Icons.chevron_right,
                color: AppColors.inkMuted,
              ),
              onTap: () => onOpen(section),
            ),
          ],
        ],
      ),
    );
  }
}
