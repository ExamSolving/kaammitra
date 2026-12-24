import 'package:kaammitra_mobile/core/localization/localized_text.dart';

/// One message in the list. The backend writes the texts, so an older app
/// can show new kinds of messages too.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.kind,
    required this.createdAt,
    required this.isRead,
    this.targetId = '',
  });

  final String id;
  final LocalizedText title;
  final LocalizedText body;

  /// What it is about, for example "worker". Decides which page opens.
  final String kind;

  /// The ID of what it is about.
  final String targetId;
  final DateTime createdAt;
  final bool isRead;
}
