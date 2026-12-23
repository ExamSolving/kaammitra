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
    super.key,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const BrandAppBar(),
      body: MessageView(
        icon: icon,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
      ),
    );
  }
}
