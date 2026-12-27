import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/entitlement.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/repositories/plan_repository.dart';

final planRepositoryProvider = Provider<PlanRepository>(
  (ref) => throw StateError('planRepositoryProvider is set in bootstrap.'),
);

final entitlementProvider = StreamProvider.autoDispose
    .family<Entitlement?, String>(
      (ref, String uid) =>
          ref.watch(planRepositoryProvider).watchEntitlement(uid),
    );
