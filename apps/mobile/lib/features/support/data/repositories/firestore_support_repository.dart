import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/features/support/data/models/support_models.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/account_deletion.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';
import 'package:kaammitra_mobile/features/support/domain/repositories/support_repository.dart';

typedef _Snapshot = QuerySnapshot<Map<String, dynamic>>;
typedef _Document = QueryDocumentSnapshot<Map<String, dynamic>>;

/// Reads the own records directly. Cloud Functions make every change.
class FirestoreSupportRepository implements SupportRepository {
  const FirestoreSupportRepository(this._firestore, this._backend);

  static const int _maxTickets = 30;

  final FirebaseFirestore _firestore;
  final BackendClient _backend;

  @override
  Future<void> report(ReportDraft draft, {required String requestId}) =>
      _backend.call(
        'createReport',
        payload: SupportModels.report(draft),
        requestId: requestId,
      );

  @override
  Future<void> setBlocked(String personId, {required bool isBlocked}) =>
      _backend.call(
        'blockUser',
        payload: <String, Object?>{'userId': personId, 'isBlocked': isBlocked},
      );

  @override
  Stream<List<BlockedPerson>> watchBlocked(String uid) => _firestore
      .collection('users/$uid/blocks')
      .snapshots()
      .map(
        (_Snapshot snapshot) => <BlockedPerson>[
          for (final _Document item in snapshot.docs)
            BlockedPerson(
              uid: item.id,
              name: switch (item.data()['name']) {
                final String name => name,
                _ => '',
              },
            ),
        ],
      )
      .handleError(_rethrow);

  @override
  Stream<List<SupportTicket>> watchTickets(String uid) => _firestore
      .collection('support_tickets')
      .where('userId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(_maxTickets)
      .snapshots()
      .map(
        (_Snapshot snapshot) => snapshot.docs
            .map((_Document item) => SupportModels.ticket(item.id, item.data()))
            .nonNulls
            .toList(),
      )
      .handleError(_rethrow);

  /// The rules allow only a query that leaves out the notes of staff. It
  /// needs no index, because the messages are sorted here.
  @override
  Stream<List<SupportMessage>> watchMessages(String uid, String ticketId) =>
      _firestore
          .collection('support_tickets/$ticketId/messages')
          .where('userId', isEqualTo: uid)
          .where('isInternal', isEqualTo: false)
          .snapshots()
          .map(
            (_Snapshot snapshot) =>
                snapshot.docs
                    .map((_Document item) => SupportModels.message(item.data()))
                    .nonNulls
                    .toList()
                  ..sort(
                    (SupportMessage a, SupportMessage b) =>
                        a.at.compareTo(b.at),
                  ),
          )
          .handleError(_rethrow);

  @override
  Future<String> ask(
    SupportCategory category,
    String text, {
    required String requestId,
  }) async {
    final Map<String, Object?> result = await _backend.call(
      'saveSupportTicket',
      payload: SupportModels.question(category, text),
      requestId: requestId,
    );
    return switch (result['ticketId']) {
      final String id => id,
      _ => throw const UnexpectedFailure('ticketId is missing'),
    };
  }

  @override
  Future<void> reply(
    String ticketId,
    String text, {
    required String requestId,
  }) => _backend.call(
    'saveSupportTicket',
    payload: SupportModels.reply(ticketId, text),
    requestId: requestId,
  );

  @override
  Future<void> close(String ticketId) => _backend.call(
    'saveSupportTicket',
    payload: <String, Object?>{'action': 'close', 'ticketId': ticketId},
  );

  @override
  Stream<AccountDeletion?> watchDeletion(String uid) => _firestore
      .doc('deletion_requests/$uid')
      .snapshots()
      .map(
        (DocumentSnapshot<Map<String, dynamic>> snapshot) =>
            SupportModels.deletion(snapshot.data()),
      )
      .handleError(_rethrow);

  @override
  Future<void> requestDeletion() => _backend.call(
    'requestAccountDeletion',
    payload: const <String, Object?>{'action': 'request', 'source': 'app'},
  );

  @override
  Future<void> cancelDeletion() => _backend.call(
    'requestAccountDeletion',
    payload: const <String, Object?>{'action': 'cancel'},
  );

  static Never _rethrow(Object error) => throw error is FirebaseException
      ? mapBackendError(status: error.code)
      : error;
}
