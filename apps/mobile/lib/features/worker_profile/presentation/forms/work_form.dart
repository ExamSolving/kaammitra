import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/page_parts.dart';
import 'package:kaammitra_mobile/core/utils/contact_details.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/indian_phone.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_form.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Experience, prices and a short text.
class WorkForm extends ConsumerStatefulWidget {
  const WorkForm({
    required this.profile,
    required this.saveLabel,
    required this.onSaved,
    super.key,
  });

  final WorkerProfile profile;
  final String saveLabel;
  final ValueChanged<bool> onSaved;

  @override
  ConsumerState<WorkForm> createState() => _WorkFormState();
}

class _WorkFormState extends ConsumerState<WorkForm> {
  static const int _maxRupees = 10000;

  static String _rupees(int? paise) => paise == null ? '' : '${paise ~/ 100}';

  late final TextEditingController _years = TextEditingController(
    text: widget.profile.experienceYears?.toString(),
  );
  late final TextEditingController _visit = TextEditingController(
    text: _rupees(widget.profile.visitChargePaise),
  );
  late final TextEditingController _starting = TextEditingController(
    text: _rupees(widget.profile.startingPricePaise),
  );
  late final TextEditingController _about = TextEditingController(
    text: widget.profile.about,
  );
  bool _showErrors = false;

  @override
  void dispose() {
    _years.dispose();
    _visit.dispose();
    _starting.dispose();
    _about.dispose();
    super.dispose();
  }

  static int? _number(TextEditingController field) =>
      int.tryParse(IndianPhone.toLatinDigits(field.text));

  bool get _areYearsValid {
    final int? years = _number(_years);
    return years != null && years <= 60;
  }

  static bool _isPriceValid(TextEditingController field) =>
      field.text.isEmpty || (_number(field) ?? _maxRupees + 1) <= _maxRupees;

  static int? _paise(TextEditingController field) {
    final int? rupees = _number(field);
    return rupees == null ? null : rupees * 100;
  }

  Future<bool?> _save() async {
    final int? years = _number(_years);
    if (years == null ||
        !_areYearsValid ||
        !_isPriceValid(_visit) ||
        !_isPriceValid(_starting) ||
        hasContactDetails(_about.text)) {
      setState(() => _showErrors = true);
      return null;
    }
    await ref
        .read(workerRepositoryProvider)
        .saveWork(
          experienceYears: years,
          visitChargePaise: _paise(_visit),
          startingPricePaise: _paise(_starting),
          about: _about.text.trim(),
        );
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    const Widget gap = SizedBox(height: AppSpacing.lg);

    return SectionForm(
      saveLabel: widget.saveLabel,
      onSave: _save,
      onSaved: widget.onSaved,
      builder: (BuildContext context, {required bool isEnabled}) {
        AppTextField number(
          String key,
          String label,
          TextEditingController controller, {
          required int digits,
          String? helper,
          String? prefix,
          String? error,
        }) => AppTextField(
          key: ValueKey<String>(key),
          label: label,
          controller: controller,
          helper: helper,
          prefixText: prefix,
          error: error,
          isEnabled: isEnabled,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp('[0-9०-९]')),
            LengthLimitingTextInputFormatter(digits),
          ],
        );

        String? priceError(TextEditingController field) =>
            _showErrors && !_isPriceValid(field) ? l10n.workerPriceError : null;

        return <Widget>[
          FormSection(
            children: <Widget>[
              number(
                'years',
                l10n.workerYears,
                _years,
                digits: 2,
                error: _showErrors && !_areYearsValid
                    ? l10n.workerYearsError
                    : null,
              ),
              gap,
              number(
                'visit',
                l10n.workerVisitCharge,
                _visit,
                digits: 5,
                prefix: '₹ ',
                helper: l10n.workerVisitChargeHelper,
                error: priceError(_visit),
              ),
              gap,
              number(
                'starting',
                l10n.workerStartingPrice,
                _starting,
                digits: 5,
                prefix: '₹ ',
                helper: l10n.workerStartingPriceHelper,
                error: priceError(_starting),
              ),
              gap,
              AppTextField(
                key: const ValueKey<String>('about'),
                label: l10n.workerAbout,
                controller: _about,
                helper: l10n.workerAboutHelper,
                maxLines: 4,
                maxLength: 300,
                isEnabled: isEnabled,
                error: _showErrors && hasContactDetails(_about.text)
                    ? l10n.workerAboutError
                    : null,
              ),
            ],
          ),
        ];
      },
    );
  }
}
