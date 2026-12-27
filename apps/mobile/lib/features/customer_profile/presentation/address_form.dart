import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/feedback.dart';
import 'package:kaammitra_mobile/core/design/widgets/form_texts.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/errors/failure_messages.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/application/selected_area_controller.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/presentation/area_bar.dart';
import 'package:kaammitra_mobile/features/customer_profile/application/address_providers.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/address_labels.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/exact_position_field.dart';
import 'package:kaammitra_mobile/features/customer_profile/presentation/save_notice.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class AddressForm extends ConsumerStatefulWidget {
  const AddressForm({
    required this.existing,
    required this.addresses,
    required this.onChooseArea,
    required this.onDone,
    super.key,
  });

  /// Null for a new address.
  final Address? existing;
  final List<Address> addresses;
  final Future<ServiceArea?> Function(String? selectedId) onChooseArea;
  final VoidCallback onDone;

  @override
  ConsumerState<AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends ConsumerState<AddressForm> {
  late final TextEditingController _line1 = TextEditingController(
    text: widget.existing?.line1,
  );
  late final TextEditingController _landmark = TextEditingController(
    text: widget.existing?.landmark,
  );
  late final TextEditingController _pincode = TextEditingController(
    text: widget.existing?.pincode,
  );
  late AddressLabel _label = widget.existing?.label ?? AddressLabel.home;
  late GeoPosition? _position = widget.existing?.position;
  late bool _isMain = _wasMain;
  String? _areaId;
  bool _isBusy = false;
  bool _showErrors = false;
  Object? _failure;

  /// The first address is always the main one.
  bool get _wasMain =>
      widget.addresses.isEmpty ||
      (widget.existing != null &&
          ref.read(mainAddressProvider)?.id == widget.existing!.id);

  Set<AddressField> get _problems => addressProblems(
    line1: _line1.text,
    landmark: _landmark.text,
    areaId: _areaId,
    pincode: IndianPhone.toLatinDigits(_pincode.text),
  );

  @override
  void initState() {
    super.initState();
    final Address? existing = widget.existing;
    if (existing != null) {
      _areaId = existing.areaId;
    } else if (ref.read(selectedAreaProvider) case final ServiceArea area) {
      _setArea(area);
    }
  }

  @override
  void dispose() {
    _line1.dispose();
    _landmark.dispose();
    _pincode.dispose();
    super.dispose();
  }

  /// Fills in the PIN code of the place, but never replaces one that the
  /// person typed.
  void _setArea(ServiceArea area) {
    final List<String> suggested =
        ref.read(areaByIdProvider(_areaId ?? ''))?.pincodes ?? const <String>[];
    if (_pincode.text.isEmpty || suggested.contains(_pincode.text)) {
      _pincode.text = area.pincodes.firstOrNull ?? '';
    }
    _areaId = area.id;
  }

  Future<void> _chooseArea() async {
    final ServiceArea? area = await widget.onChooseArea(_areaId);
    if (area != null && mounted) {
      setState(() {
        if (area.id != _areaId) {
          // It belonged to the other place.
          _position = null;
        }
        _setArea(area);
      });
    }
  }

  Future<void> _run(Future<SaveStatus> Function(String uid) change) async {
    final UserProfile? profile = ref.read(currentProfileProvider);
    if (profile == null || _isBusy) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    try {
      final SaveStatus status = await change(profile.uid);
      if (mounted) {
        showSaveNotice(context, status);
        widget.onDone();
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

  Future<void> _save() async {
    // The list can fill up on another phone while this form is open.
    final String? id = widget.existing?.id ?? freeAddressSlot(widget.addresses);
    final String? areaId = _areaId;
    if (id == null || areaId == null || _problems.isNotEmpty) {
      setState(() => _showErrors = true);
      return;
    }
    await _run(
      (String uid) => ref
          .read(addressRepositoryProvider)
          .save(
            uid,
            Address(
              id: id,
              label: _label,
              line1: _line1.text.trim(),
              landmark: _landmark.text.trim(),
              areaId: areaId,
              pincode: IndianPhone.toLatinDigits(_pincode.text),
              position: _position,
            ),
            isMain: _isMain,
          ),
    );
  }

  Future<void> _delete(Address address) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool isConfirmed = await showConfirmDialog(
      context,
      title: l10n.addressDeleteTitle,
      body: l10n.addressDeleteBody,
      confirmLabel: l10n.actionDelete,
      isDestructive: true,
    );
    if (!isConfirmed || !mounted) {
      return;
    }
    final List<Address> left = widget.addresses
        .where((Address other) => other.id != address.id)
        .toList();
    final String? mainId = ref.read(mainAddressProvider)?.id;
    await _run(
      (String uid) => ref
          .read(addressRepositoryProvider)
          .delete(uid, address.id, nextMainId: mainAddress(left, mainId)?.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TextTheme text = Theme.of(context).textTheme;
    final Address? existing = widget.existing;
    final Object? failure = _failure;
    final ServiceArea? area = ref.watch(areaByIdProvider(_areaId ?? ''));
    final Set<AddressField> problems = _showErrors
        ? _problems
        : const <AddressField>{};
    const Widget gap = SizedBox(height: AppSpacing.lg);

    void refreshErrors(String _) {
      if (_showErrors) {
        setState(() {});
      }
    }

    return PageBody(
      bottom: AppButton(
        label: l10n.addressSave,
        isLoading: _isBusy,
        onPressed: () => unawaited(_save()),
      ),
      // A column keeps every field alive, so scrolling never loses text.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            FormSection(
              children: <Widget>[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final AddressLabel label in AddressLabel.values)
                      ChoiceChip(
                        avatar: Icon(label.icon),
                        label: Text(label.text(l10n)),
                        selected: label == _label,
                        onSelected: _isBusy
                            ? null
                            : (bool _) => setState(() => _label = label),
                      ),
                  ],
                ),
                gap,
                AreaField(
                  area: area,
                  error: problems.contains(AddressField.area)
                      ? l10n.addressAreaError
                      : null,
                  onTap: _isBusy ? null : () => unawaited(_chooseArea()),
                ),
                gap,
                AppTextField(
                  key: const ValueKey<String>('line1'),
                  label: l10n.addressLine,
                  controller: _line1,
                  helper: l10n.addressLineHelper,
                  error: problems.contains(AddressField.line1)
                      ? l10n.addressLineError
                      : null,
                  isEnabled: !_isBusy,
                  keyboardType: TextInputType.streetAddress,
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(120),
                  ],
                  onChanged: refreshErrors,
                ),
                gap,
                AppTextField(
                  key: const ValueKey<String>('landmark'),
                  label: l10n.addressLandmark,
                  controller: _landmark,
                  helper: l10n.addressLandmarkHelper,
                  isEnabled: !_isBusy,
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(80),
                  ],
                ),
                gap,
                AppTextField(
                  key: const ValueKey<String>('pincode'),
                  label: l10n.addressPincode,
                  controller: _pincode,
                  error: problems.contains(AddressField.pincode)
                      ? l10n.addressPincodeError
                      : null,
                  isEnabled: !_isBusy,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp('[0-9०-९]')),
                    LengthLimitingTextInputFormatter(6),
                  ],
                  onChanged: refreshErrors,
                ),
              ],
            ),
            FormSection(
              children: <Widget>[
                ExactPositionField(
                  position: _position,
                  area: area,
                  isEnabled: !_isBusy,
                  onChanged: (GeoPosition? position) =>
                      setState(() => _position = position),
                ),
                if (!_wasMain)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.addressMakeMain, style: text.bodyLarge),
                    value: _isMain,
                    onChanged: _isBusy
                        ? null
                        : (bool value) => setState(() => _isMain = value),
                  ),
              ],
            ),
            if (failure != null) FieldError(failureMessage(l10n, failure)),
            if (existing != null)
              AppButton(
                label: l10n.addressDelete,
                icon: Icons.delete_outline,
                kind: AppButtonKind.text,
                onPressed: _isBusy ? null : () => unawaited(_delete(existing)),
              ),
          ],
        ),
      ),
    );
  }
}
