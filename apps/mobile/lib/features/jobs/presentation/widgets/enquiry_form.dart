import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_colors.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/choice_card.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/utils/contact_details.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/customer_profile/application/address_providers.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/address_labels.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/presentation/worker_texts.dart';
import 'package:kaammitra_mobile/features/jobs/application/job_providers.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/job_texts.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/enquiry_photos.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/enquiry_slip.dart';
import 'package:kaammitra_mobile/features/jobs/presentation/widgets/when_picker.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// First the details, then a last look, then sending.
class EnquiryForm extends ConsumerStatefulWidget {
  const EnquiryForm({
    required this.worker,
    required this.serviceId,
    required this.onAddAddress,
    required this.onSent,
    this.description = '',
    this.isRepeat = false,
    super.key,
  });

  final ListedWorker worker;
  final String serviceId;

  /// Filled in from an earlier enquiry.
  final String description;
  final bool isRepeat;
  final VoidCallback onAddAddress;
  final ValueChanged<String> onSent;

  @override
  ConsumerState<EnquiryForm> createState() => _EnquiryFormState();
}

class _EnquiryFormState extends ConsumerState<EnquiryForm> {
  late final TextEditingController _description = TextEditingController(
    text: widget.description,
  );
  final List<EnquiryPhoto> _photos = <EnquiryPhoto>[];
  late String _serviceId = widget.serviceId;
  late DateTime _day;
  late TimeSlot _slot;
  bool _isUrgent = false;

  /// Null means the main address.
  String? _addressId;
  bool _showErrors = false;

  /// Set during the last look. Every attempt to send uses the same ID, so
  /// the backend creates only one enquiry.
  String? _requestId;
  bool _isBusy = false;
  Object? _failure;

  @override
  void initState() {
    super.initState();
    final ({DateTime day, TimeSlot slot}) first = firstPossibleTime(
      DateTime.now(),
    );
    _day = first.day;
    _slot = first.slot;
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  String? _descriptionError(AppLocalizations l10n) {
    if (hasContactDetails(_description.text)) {
      return l10n.workerAboutError;
    }
    return _description.text.trim().length < EnquiryRules.minDescription
        ? l10n.enquiryProblemError
        : null;
  }

  /// The backend decides; this only saves a useless attempt.
  bool _isTooFar(Address address) {
    final double? km = widget.worker.distanceKmFrom(
      ref.read(areaByIdProvider(address.areaId))?.centroid,
    );
    final int? radius = widget.worker.radiusKm;
    return km != null && radius != null && km > radius;
  }

  void _review(Address? address) {
    FocusScope.of(context).unfocus();
    final bool isReady =
        _descriptionError(AppLocalizations.of(context)) == null &&
        address != null &&
        !_isTooFar(address) &&
        isPossibleTime(DateTime.now(), _day, _slot) &&
        _photos.every((EnquiryPhoto photo) => photo.id != null);
    setState(() {
      _showErrors = !isReady;
      _failure = null;
      _requestId = isReady ? newRequestId() : null;
    });
  }

  Future<void> _send(Address address, String requestId) async {
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    try {
      final ({String id, bool isExisting}) result = await ref
          .read(jobRepositoryProvider)
          .send(
            EnquiryDraft(
              workerId: widget.worker.id,
              serviceId: _serviceId,
              description: _description.text,
              photoIds: _photos
                  .map((EnquiryPhoto photo) => photo.id)
                  .nonNulls
                  .toList(),
              day: _day,
              slot: _slot,
              isUrgent: _isUrgent,
              addressId: address.id,
              isRepeat: widget.isRepeat,
            ),
            requestId: requestId,
          );
      if (mounted) {
        final AppLocalizations l10n = AppLocalizations.of(context);
        showNotice(
          context,
          result.isExisting ? l10n.enquiryExisting : l10n.enquirySent,
        );
        widget.onSent(result.id);
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _failure = error;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Address> addresses =
        ref.watch(addressesProvider).value ?? const <Address>[];
    final Address? address =
        addresses.where((Address item) => item.id == _addressId).firstOrNull ??
        ref.watch(mainAddressProvider);
    final String? requestId = _requestId;
    final bool isReview = requestId != null && address != null;
    return PopScope(
      // "Back" during the last look returns to the details.
      canPop: !isReview,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop && !_isBusy) {
          setState(() => _requestId = null);
        }
      },
      child: SingleChildScrollView(
        key: ValueKey<bool>(isReview),
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: isReview
              ? _reviewParts(context, address, requestId)
              : _detailParts(context, addresses, address),
        ),
      ),
    );
  }

  List<Widget> _detailParts(
    BuildContext context,
    List<Address> addresses,
    Address? address,
  ) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String language = Localizations.localeOf(context).languageCode;
    final bool isSending = _photos.any((EnquiryPhoto photo) => photo.isSending);
    final bool isAway =
        widget.worker.availabilityAt(DateTime.now()) !=
        WorkerAvailability.available;
    const Widget gap = SizedBox(height: AppSpacing.xl);

    return <Widget>[
      Text(
        l10n.enquiryTo(widget.worker.displayName),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (isAway)
        Text(
          availabilityText(context, widget.worker),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.warningText),
        ),
      const SizedBox(height: AppSpacing.lg),
      if (widget.worker.serviceIds.length > 1) ...<Widget>[
        SectionLabel(l10n.enquiryService),
        Wrap(
          spacing: AppSpacing.sm,
          children: <Widget>[
            for (final String id in widget.worker.serviceIds)
              ChoiceChip(
                label: Text(serviceNameOf(ref, context, id)),
                selected: id == _serviceId,
                onSelected: (_) => setState(() => _serviceId = id),
              ),
          ],
        ),
        gap,
      ],
      AppTextField(
        label: l10n.enquiryProblem,
        hint: l10n.enquiryProblemHint,
        controller: _description,
        maxLines: 4,
        maxLength: EnquiryRules.maxDescription,
        error: _showErrors ? _descriptionError(l10n) : null,
        onChanged: (_) {
          if (_showErrors) {
            setState(() {});
          }
        },
      ),
      const SizedBox(height: AppSpacing.lg),
      EnquiryPhotos(photos: _photos, onChanged: () => setState(() {})),
      if (_showErrors &&
          _photos.any((EnquiryPhoto photo) => photo.failure != null))
        FieldError(l10n.enquiryPhotoError),
      gap,
      WhenPicker(
        day: _day,
        slot: _slot,
        onChanged: (DateTime day, TimeSlot slot) => setState(() {
          _day = day;
          _slot = slot;
        }),
      ),
      if (_showErrors && !isPossibleTime(DateTime.now(), _day, _slot))
        FieldError(l10n.enquiryTimeOver),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.enquiryUrgentSwitch),
        value: _isUrgent,
        onChanged: (bool value) => setState(() => _isUrgent = value),
      ),
      const SizedBox(height: AppSpacing.lg),
      SectionLabel(l10n.enquiryWhere, note: l10n.addressLineHelper),
      for (final Address item in addresses)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: ChoiceCard(
            title: item.label.text(l10n),
            body: _addressText(item, language),
            isSelected: item.id == address?.id,
            onTap: () => setState(() => _addressId = item.id),
          ),
        ),
      if (addresses.length < Address.slots.length)
        AppButton(
          label: l10n.addressAdd,
          icon: Icons.add_location_alt_outlined,
          kind: addresses.isEmpty
              ? AppButtonKind.secondary
              : AppButtonKind.text,
          onPressed: widget.onAddAddress,
        ),
      if (_showErrors && address == null) FieldError(l10n.enquiryNoAddress),
      if (address != null && _isTooFar(address)) FieldError(l10n.enquiryTooFar),
      gap,
      AppButton(
        label: isSending ? l10n.photoSending : l10n.actionContinue,
        onPressed: isSending ? null : () => _review(address),
      ),
    ];
  }

  String _addressText(Address address, String language) => <String>[
    address.line1,
    ref.watch(areaByIdProvider(address.areaId))?.name.resolve(language) ?? '',
  ].where((String part) => part.isNotEmpty).join(', ');

  List<Widget> _reviewParts(
    BuildContext context,
    Address address,
    String requestId,
  ) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final String language = Localizations.localeOf(context).languageCode;
    final Object? failure = _failure;
    final List<(String, String)> facts = <(String, String)>[
      (l10n.enquiryService, serviceNameOf(ref, context, _serviceId)),
      (l10n.enquiryProblem, _description.text.trim()),
      (
        l10n.enquiryWhen,
        <String>[
          if (_isUrgent) l10n.enquiryUrgent,
          dayText(context, _day),
          slotText(l10n, _slot),
        ].join(' · '),
      ),
      (l10n.enquiryWhere, _addressText(address, language)),
    ];
    return <Widget>[
      Text(l10n.workerSubmitCheck, style: text.titleLarge),
      const SizedBox(height: AppSpacing.md),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.enquiryTo(widget.worker.displayName),
              style: text.titleMedium,
            ),
            for (final (String label, String value) in facts) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                label,
                style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
              ),
              Text(value, style: text.bodyLarge),
            ],
            if (_photos.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                children: <Widget>[
                  for (final EnquiryPhoto photo in _photos)
                    PhotoPreview(photo: photo),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        l10n.enquiryPrivacy,
        style: text.bodyMedium?.copyWith(color: AppColors.inkMuted),
      ),
      if (failure != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: FieldError(enquiryFailureMessage(l10n, failure)),
        ),
      const SizedBox(height: AppSpacing.lg),
      AppButton(
        label: l10n.enquirySend,
        isLoading: _isBusy,
        onPressed: () => unawaited(_send(address, requestId)),
      ),
      const SizedBox(height: AppSpacing.sm),
      AppButton(
        label: l10n.actionEdit,
        kind: AppButtonKind.text,
        onPressed: _isBusy ? null : () => setState(() => _requestId = null),
      ),
    ];
  }
}
