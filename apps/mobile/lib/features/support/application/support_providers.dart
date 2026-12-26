import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/account_deletion.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';
import 'package:kaammitra_mobile/features/support/domain/repositories/support_repository.dart';

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => throw StateError('supportRepositoryProvider is set in bootstrap.'),
);

final _uidProvider = Provider<String?>(
  (ref) => ref.watch(
    currentProfileProvider.select((UserProfile? profile) => profile?.uid),
  ),
);

final blockedPeopleProvider = StreamProvider<List<BlockedPerson>>((ref) {
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? Stream<List<BlockedPerson>>.value(const <BlockedPerson>[])
      : ref.watch(supportRepositoryProvider).watchBlocked(uid);
});

/// For hiding people in lists. Empty while loading.
final blockedIdsProvider = Provider<Set<String>>(
  (ref) => <String>{
    for (final BlockedPerson person
        in ref.watch(blockedPeopleProvider).value ?? const <BlockedPerson>[])
      person.uid,
  },
);

final ticketsProvider = StreamProvider.autoDispose<List<SupportTicket>>((ref) {
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? Stream<List<SupportTicket>>.value(const <SupportTicket>[])
      : ref.watch(supportRepositoryProvider).watchTickets(uid);
});

final ticketMessagesProvider = StreamProvider.autoDispose
    .family<List<SupportMessage>, String>((ref, String ticketId) {
      final String? uid = ref.watch(_uidProvider);
      return uid == null
          ? Stream<List<SupportMessage>>.value(const <SupportMessage>[])
          : ref.watch(supportRepositoryProvider).watchMessages(uid, ticketId);
    });

/// Null when no deletion is planned.
final accountDeletionProvider = StreamProvider.autoDispose<AccountDeletion?>((
  ref,
) {
  final String? uid = ref.watch(_uidProvider);
  return uid == null
      ? Stream<AccountDeletion?>.value(null)
      : ref.watch(supportRepositoryProvider).watchDeletion(uid);
});
