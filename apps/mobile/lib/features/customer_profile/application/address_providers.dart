import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/features/auth/application/auth_providers.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/repositories/address_repository.dart';

final addressRepositoryProvider = Provider<AddressRepository>(
  (ref) => throw StateError('addressRepositoryProvider is set in bootstrap.'),
);

/// Stays in the loading state until somebody is signed in.
final addressesProvider = StreamProvider.autoDispose<List<Address>>((ref) {
  final String? uid = ref.watch(
    currentProfileProvider.select((UserProfile? profile) => profile?.uid),
  );
  return uid == null
      ? const Stream<List<Address>>.empty()
      : ref.watch(addressRepositoryProvider).watch(uid);
});

/// Null while loading and when there is no address.
final mainAddressProvider = Provider.autoDispose<Address?>(
  (ref) => mainAddress(
    ref.watch(addressesProvider).value ?? const <Address>[],
    ref.watch(
      currentProfileProvider.select(
        (UserProfile? profile) => profile?.defaultAddressId,
      ),
    ),
  ),
);
