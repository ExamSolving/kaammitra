import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';

/// Every method throws an `AppFailure` on error.
abstract interface class AddressRepository {
  /// In the order in which they were added.
  Stream<List<Address>> watch(String uid);

  /// Adds or replaces the address. With [isMain] it also becomes the main one.
  Future<SaveStatus> save(String uid, Address address, {required bool isMain});

  Future<SaveStatus> setMain(String uid, String addressId);

  /// [nextMainId] is the main address afterwards, or null when none is left.
  Future<SaveStatus> delete(
    String uid,
    String addressId, {
    required String? nextMainId,
  });
}
