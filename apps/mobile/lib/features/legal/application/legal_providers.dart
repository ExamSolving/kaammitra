import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/features/legal/domain/entities/legal_notice.dart';
import 'package:kaammitra_mobile/features/legal/domain/repositories/legal_repository.dart';

final legalRepositoryProvider = Provider<LegalRepository>(
  (ref) => throw StateError('legalRepositoryProvider is set in bootstrap.'),
);

final legalNoticeProvider = FutureProvider.autoDispose
    .family<LegalNotice, String>(
      (ref, String id) => ref.watch(legalRepositoryProvider).getNotice(id),
    );
