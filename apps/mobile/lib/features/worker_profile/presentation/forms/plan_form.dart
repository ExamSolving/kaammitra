import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/config/plan_sales.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/plan_cards.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_form.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Which plan a new worker wants. Free is chosen already, and nothing is paid
/// here: the team checks the profile first.
class PlanForm extends ConsumerStatefulWidget {
  const PlanForm({
    required this.initial,
    required this.saveLabel,
    required this.onSaved,
    super.key,
  });

  final String initial;
  final String saveLabel;
  final ValueChanged<bool> onSaved;

  @override
  ConsumerState<PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends ConsumerState<PlanForm> {
  late String _tier = widget.initial;

  Future<bool?> _save() async {
    // The usual case costs no request.
    if (_tier != widget.initial) {
      await ref.read(workerRepositoryProvider).savePlan(_tier);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<PlanOffer> offers = ref.watch(
      appConfigProvider.select((AppConfig config) => config.plans.offers),
    );
    final bool sellsPlans = ref.watch(sellsPlansProvider);
    return SectionForm(
      saveLabel: widget.saveLabel,
      onSave: _save,
      onSaved: widget.onSaved,
      builder: (BuildContext context, {required bool isEnabled}) => <Widget>[
        SectionLabel(l10n.planChoose, note: l10n.planChooseNote),
        PlanCards(
          offers: offers,
          durationDays: PlanCards.durations(offers).firstOrNull ?? 0,
          selectedTier: _tier,
          showsPrices: sellsPlans,
          onSelected: isEnabled
              ? (PlanOffer offer) => setState(() => _tier = offer.tier)
              : null,
        ),
        if (_tier != PlanOffer.freeTier) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          NoticeBox(
            icon: Icons.info_outline,
            message: sellsPlans ? l10n.planPayLater : l10n.planNotSold,
          ),
        ],
      ],
    );
  }
}
