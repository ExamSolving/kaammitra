import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/choice_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/load_error_view.dart';
import 'package:kaammitra_mobile/core/design/widgets/skeleton.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/service_look.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_form.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// As many services as the plan allows. The first one that is tapped is the main one.
class ServicesForm extends ConsumerStatefulWidget {
  const ServicesForm({
    required this.initial,
    required this.isLocked,
    required this.saveLabel,
    required this.onSaved,
    super.key,
  });

  final List<String> initial;

  /// While staff check the profile.
  final bool isLocked;
  final String saveLabel;
  final ValueChanged<bool> onSaved;

  @override
  ConsumerState<ServicesForm> createState() => _ServicesFormState();
}

class _ServicesFormState extends ConsumerState<ServicesForm> {
  late final List<String> _chosen = <String>[...widget.initial];
  String? _error;

  void _toggle(String id) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int limit = ref.read(entryLimitsProvider).services;
    setState(() {
      _error = null;
      if (_chosen.contains(id)) {
        _chosen.remove(id);
      } else if (_chosen.length < limit ||
          // Saved with a larger plan. It may stay, hidden.
          widget.initial.contains(id)) {
        _chosen.add(id);
      } else {
        _error = l10n.workerServicesLimit(limit);
      }
    });
  }

  Future<bool?> _save() async {
    if (_chosen.isEmpty) {
      setState(() => _error = AppLocalizations.of(context).workerServicesError);
      return null;
    }
    return ref.read(workerRepositoryProvider).saveServices(_chosen);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String language = Localizations.localeOf(context).languageCode;
    final PlanLimits limits = ref.watch(entryLimitsProvider);
    // What customers see now. The rest waits for the payment.
    final int shown = ref.watch(ownLimitsProvider).services;
    return ref
        .watch(activeServicesProvider)
        .when(
          skipLoadingOnReload: true,
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.screen),
            child: SkeletonGroup(child: Skeleton(height: 200)),
          ),
          error: (Object error, StackTrace stack) => LoadErrorView(
            message: failureMessage(l10n, error),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(activeServicesProvider),
          ),
          data: (List<ServiceCategory> services) => SectionForm(
            saveLabel: widget.saveLabel,
            onSave: _save,
            onSaved: widget.onSaved,
            builder: (BuildContext context, {required bool isEnabled}) =>
                <Widget>[
                  SectionLabel(
                    limits.hasAnyServices
                        ? l10n.workerServicesAny
                        : l10n.workerServicesTitle(limits.services),
                    note: widget.isLocked
                        ? l10n.workerLocked
                        : l10n.workerServicesNote,
                  ),
                  for (final ServiceCategory service in services)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: ChoiceCard(
                        icon: ServiceLook.of(
                          service.iconKey,
                          context.palette,
                        ).icon,
                        title: service.name.resolve(language),
                        body: _chosen.firstOrNull == service.id
                            ? l10n.workerMainService
                            : _chosen.indexOf(service.id) >= limits.services
                            ? l10n.planHiddenItem
                            : _chosen.indexOf(service.id) >= shown
                            ? l10n.planAfterPaying
                            : null,
                        isSelected: _chosen.contains(service.id),
                        onTap: () {
                          if (isEnabled && !widget.isLocked) {
                            _toggle(service.id);
                          }
                        },
                      ),
                    ),
                  if (_error case final String error) FieldError(error),
                ],
          ),
        );
  }
}
