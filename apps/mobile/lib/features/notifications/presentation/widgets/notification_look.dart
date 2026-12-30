import 'package:kaammitra_mobile/core/design/tokens/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// The symbol and colours of a message, by what it is about. An unknown kind
/// from a newer backend gets the bell.
class NotificationLook {
  const NotificationLook._(this.icon, this.color, this.background);

  factory NotificationLook.of(String kind, AppPalette palette) =>
      switch (kind) {
        'sent_enquiry' || 'received_enquiry' => NotificationLook._(
          Icons.handyman_outlined,
          palette.primary,
          palette.primarySoft,
        ),
        'worker' => NotificationLook._(
          Icons.badge_outlined,
          palette.success,
          palette.successSoft,
        ),
        'own_reviews' => NotificationLook._(
          Icons.star_outline,
          palette.warningText,
          palette.warningSoft,
        ),
        'own_plan' => NotificationLook._(
          Icons.workspace_premium_outlined,
          palette.violet,
          palette.violetSoft,
        ),
        'support' || 'support_ticket' => NotificationLook._(
          Icons.support_agent,
          palette.teal,
          palette.tealSoft,
        ),
        'account_deletion' => NotificationLook._(
          Icons.delete_outline,
          palette.error,
          palette.errorSoft,
        ),
        'news' => NotificationLook._(
          Icons.campaign_outlined,
          palette.orangeDeep,
          palette.orangeSoft,
        ),
        _ => NotificationLook._(
          Icons.notifications_outlined,
          palette.primary,
          palette.primarySoft,
        ),
      };

  final IconData icon;
  final Color color;
  final Color background;
}

/// Everything about one enquiry or job, for either side.
bool isJobKind(String kind) => kind.endsWith('_enquiry');
