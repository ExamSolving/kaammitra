import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_text_field.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/notice_parts.dart';
import 'package:kaammitra_mobile/features/worker_profile/application/worker_providers.dart';
import 'package:kaammitra_mobile/features/worker_profile/presentation/widgets/section_form.dart';
import 'package:kaammitra_mobile/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The worker explains why the suspension should end.
class WorkerAppealScreen extends ConsumerStatefulWidget {
  const WorkerAppealScreen({
    required this.onDone,
    required this.onBack,
    super.key,
  });

  final VoidCallback onDone;
  final VoidCallback onBack;

  @override
  ConsumerState<WorkerAppealScreen> createState() => _WorkerAppealScreenState();
}

class _WorkerAppealScreenState extends ConsumerState<WorkerAppealScreen> {
  static const int _shortest = 10;

  final TextEditingController _note = TextEditingController();
  bool _showErrors = false;

  bool get _isValid => _note.text.trim().length >= _shortest;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<bool?> _send() async {
    if (!_isValid) {
      setState(() => _showErrors = true);
      return null;
    }
    await ref.read(workerRepositoryProvider).appeal(_note.text.trim());
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: BrandAppBar(
        title: l10n.workerAppeal,
        actions: <Widget>[ModePill(label: l10n.workerModeLabel)],
        onBack: widget.onBack,
      ),
      body: SectionForm(
        saveLabel: l10n.workerAppealSend,
        onSave: _send,
        onSaved: (_) => widget.onDone(),
        builder: (BuildContext context, {required bool isEnabled}) => <Widget>[
          NoticeBox(icon: Icons.info_outline, message: l10n.workerAppealBody),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            key: const ValueKey<String>('appeal'),
            label: l10n.workerAppealLabel,
            controller: _note,
            error: _showErrors && !_isValid ? l10n.workerAppealError : null,
            isEnabled: isEnabled,
            maxLines: 5,
            inputFormatters: <TextInputFormatter>[
              LengthLimitingTextInputFormatter(500),
            ],
          ),
        ],
      ),
    );
  }
}
