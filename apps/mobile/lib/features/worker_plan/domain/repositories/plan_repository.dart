import 'package:kaammitra_mobile/features/worker_plan/domain/entities/entitlement.dart';

/// Reading only. The app sells nothing and changes nothing.
abstract interface class PlanRepository {
  /// Null when the worker never had a plan.
  Stream<Entitlement?> watchEntitlement(String uid);
}
