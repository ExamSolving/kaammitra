import 'package:kaammitra_mobile/core/design/tokens/app_dimensions.dart';
import 'package:kaammitra_mobile/core/design/widgets/app_button.dart';
import 'package:kaammitra_mobile/core/design/widgets/brand.dart';
import 'package:kaammitra_mobile/core/design/widgets/message_view.dart';
import 'package:material_ui/material_ui.dart';

/// A full page with one message: maintenance, update needed, account on hold.
class StatusScreen extends StatelessWidget {
  const StatusScreen({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.otherLabel,
    this.onOther,
    super.key,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// A second, less important way out.
  final String? otherLabel;
  final VoidCallback? onOther;

  @override
  Widget build(BuildContext context) {
    final String? otherLabel = this.otherLabel;
    return Scaffold(
      appBar: const BrandAppBar(),
      body: MessageView(
        icon: icon,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
      bottomNavigationBar: otherLabel == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(AppSpacing.screen),
              child: AppButton(
                label: otherLabel,
                kind: AppButtonKind.text,
                onPressed: onOther,
              ),
            ),
    );
  }
}
