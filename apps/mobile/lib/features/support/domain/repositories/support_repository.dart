import 'package:kaammitra_mobile/features/support/domain/entities/account_deletion.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';

/// Reports, blocks, questions to the team and account deletion. Every method
/// throws an `AppFailure` on error. A retry uses the same request ID, so
/// nothing is sent twice.
abstract interface class SupportRepository {
  Future<void> report(ReportDraft draft, {required String requestId});

  Future<void> setBlocked(String personId, {required bool isBlocked});

  Stream<List<BlockedPerson>> watchBlocked(String uid);

  /// The newest first.
  Stream<List<SupportTicket>> watchTickets(String uid);

  /// The oldest first.
  Stream<List<SupportMessage>> watchMessages(String uid, String ticketId);

  /// Gives the ID of the new question.
  Future<String> ask(
    SupportCategory category,
    String text, {
    required String requestId,
  });

  Future<void> reply(String ticketId, String text, {required String requestId});

  Future<void> close(String ticketId);

  /// Null when nothing is planned.
  Stream<AccountDeletion?> watchDeletion(String uid);

  Future<void> requestDeletion();

  Future<void> cancelDeletion();
}
