import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/config/plan_sales.dart';
import 'package:kaammitra_mobile/core/config/plan_settings.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/services/checkout_service.dart';
import 'package:kaammitra_mobile/core/utils/money.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/worker_plan/application/plan_providers.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/plan_rights.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/repositories/plan_repository.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/plan_cards.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Every plan with its limits. An approved worker can pay for one here, where
/// this version of the app sells plans. Everybody else saves a wish.
class PlanShop extends ConsumerStatefulWidget {
  const PlanShop({required this.profile, required this.rights, super.key});

  final WorkerProfile profile;
  final PlanRights rights;

  @override
  ConsumerState<PlanShop> createState() => _PlanShopState();
}

class _PlanShopState extends ConsumerState<PlanShop> {
  /// Null until the worker taps a plan here.
  String? _tier;
  int? _duration;
  bool _isBusy = false;
  Object? _failure;
  PlanPayment? _result;

  Future<void> _run(Future<PlanPayment?> Function() work) async {
    setState(() {
      _isBusy = true;
      _failure = null;
      _result = null;
    });
    PlanPayment? result;
    Object? failure;
    try {
      result = await work();
    } on Object catch (error) {
      failure = error;
    }
    if (mounted) {
      setState(() {
        _isBusy = false;
        _failure = failure;
        _result = result;
      });
    }
  }

  Future<PlanPayment?> _pay(PlanOffer offer, String description) async {
    final PlanRepository plans = ref.read(planRepositoryProvider);
    final CheckoutService checkout = ref.read(checkoutServiceProvider);
    final String? phone = ref.read(authUserProvider).value?.phone;
    final CheckoutOrder order = await plans.createOrder(offer.id);
    final CheckoutProof? proof = await checkout.pay(
      order,
      description: description,
      phone: phone,
    );
    try {
      final PlanPayment result = await plans.finishPayment(
        order.paymentId,
        proof,
      );
      // Closed without paying. The order stays open for a second try.
      return proof == null && result == PlanPayment.pending
          ? PlanPayment.failed
          : result;
    } on Object {
      // The money may be gone, so this must never look like a failure.
      return PlanPayment.pending;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final PlanSettings settings = ref.watch(
      appConfigProvider.select((AppConfig config) => config.plans),
    );
    if (!settings.hasChoice) {
      return const SizedBox.shrink();
    }
    final List<PlanOffer> offers = settings.offers;
    final bool sellsPlans = ref.watch(sellsPlansProvider);
    final List<int> durations = PlanCards.durations(offers);
    final int duration = _duration ?? durations.firstOrNull ?? 0;
    final String? running = widget.rights.tier;
    final String current = running ?? PlanOffer.freeTier;
    final String chosen = widget.profile.chosenTier;
    final String tier =
        _tier ?? (chosen == PlanOffer.freeTier ? current : chosen);
    final PlanOffer? offer = offers
        .where(
          (PlanOffer offer) =>
              offer.tier == tier &&
              (offer.isFree || offer.durationDays == duration),
        )
        .firstOrNull;
    final bool isApproved =
        widget.profile.verification == Verification.approved;
    final bool canPay =
        sellsPlans && isApproved && offer != null && !offer.isFree;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(l10n.planChoose),
        if (sellsPlans && durations.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: <ButtonSegment<int>>[
                for (final int days in durations)
                  ButtonSegment<int>(
                    value: days,
                    label: Text(l10n.planDays(days)),
                  ),
              ],
              selected: <int>{duration},
              onSelectionChanged: _isBusy
                  ? null
                  : (Set<int> days) => setState(() => _duration = days.first),
            ),
          ),
        PlanCards(
          offers: offers,
          durationDays: duration,
          selectedTier: tier,
          currentTier: current,
          showsPrices: sellsPlans,
          onSelected: _isBusy
              ? null
              : (PlanOffer offer) => setState(() {
                  _tier = offer.tier;
                  _failure = null;
                  _result = null;
                }),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_result case final PlanPayment result)
          NoticeBox(
            icon: switch (result) {
              PlanPayment.paid => Icons.check_circle_outline,
              PlanPayment.pending => Icons.schedule,
              PlanPayment.failed => Icons.info_outline,
            },
            tone: result == PlanPayment.paid
                ? NoticeTone.success
                : NoticeTone.warning,
            message: switch (result) {
              PlanPayment.paid => l10n.planPaid,
              PlanPayment.pending => l10n.planPending,
              PlanPayment.failed => l10n.planNotPaid,
            },
          ),
        if (_failure case final Object failure)
          FieldError(failureMessage(l10n, failure)),
        if (canPay && _result != PlanPayment.pending) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: l10n.planPay(formatPaise(offer.pricePaise)),
            isLoading: _isBusy,
            onPressed: () => unawaited(
              _run(
                () => _pay(
                  offer,
                  '${offer.name.resolve('en')}, ${offer.durationDays} days',
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.planPayNote,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: context.palette.inkMuted),
          ),
        ] else if (!canPay && tier != PlanOffer.freeTier)
          NoticeBox(
            icon: Icons.info_outline,
            message: sellsPlans ? l10n.planPayLater : l10n.planNotSold,
          ),
        if (!canPay && tier != chosen && tier != current) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: l10n.actionSave,
            isLoading: _isBusy,
            onPressed: () => unawaited(
              _run(() async {
                await ref.read(workerRepositoryProvider).savePlan(tier);
                return null;
              }),
            ),
          ),
        ],
      ],
    );
  }
}
