import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/account_deletion.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';

abstract final class SupportModels {
  static Map<String, Object?> report(ReportDraft draft) => <String, Object?>{
    'targetType': draft.target.name,
    'targetId': draft.targetId,
    'reasonCode': draft.reason.code,
    'details': draft.details.trim(),
    'photoIds': draft.photoIds,
    'alsoBlock': draft.alsoBlock,
  };

  static Map<String, Object?> question(SupportCategory category, String text) =>
      <String, Object?>{
        'action': 'create',
        'category': category.code,
        'text': text.trim(),
      };

  static Map<String, Object?> reply(String ticketId, String text) =>
      <String, Object?>{
        'action': 'reply',
        'ticketId': ticketId,
        'text': text.trim(),
      };

  /// Null for a damaged record or a state that this app does not know.
  static SupportTicket? ticket(String id, Map<String, Object?> data) {
    final Object? createdAt = data['createdAt'];
    final SupportStatus? status = SupportStatus.values
        .where((SupportStatus item) => item.code == data['status'])
        .firstOrNull;
    if (createdAt is! Timestamp || status == null) {
      return null;
    }
    return SupportTicket(
      id: id,
      number: _text(data['number']),
      category:
          SupportCategory.values
              .where((SupportCategory item) => item.code == data['category'])
              .firstOrNull ??
          SupportCategory.other,
      firstText: _text(data['firstText']),
      status: status,
      createdAt: createdAt.toDate(),
    );
  }

  static SupportMessage? message(Map<String, Object?> data) {
    final Object? at = data['at'];
    return at is Timestamp
        ? SupportMessage(
            text: _text(data['text']),
            isFromTeam: data['senderRole'] == 'staff',
            at: at.toDate(),
          )
        : null;
  }

  static AccountDeletion? deletion(Map<String, Object?>? data) {
    final Object? scheduledFor = data?['scheduledFor'];
    return data?['status'] == 'pending' && scheduledFor is Timestamp
        ? AccountDeletion(
            scheduledFor: scheduledFor.toDate(),
            waitsForJobs: data?['blockedReason'] == 'open_jobs',
          )
        : null;
  }

  static String _text(Object? value) => value is String ? value : '';
}
