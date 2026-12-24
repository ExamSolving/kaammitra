import 'dart:async';

import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/core/utils/geo.dart';
import 'package:kaammitra_mobile/core/utils/save_status.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/profile_repository.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/entities/address.dart';
import 'package:kaammitra_mobile/features/customer_profile/domain/repositories/address_repository.dart';
import 'package:kaammitra_mobile/features/legal/domain/entities/legal_notice.dart';
import 'package:kaammitra_mobile/features/legal/domain/repositories/legal_repository.dart';

class FakePreferencesStore implements PreferencesStore {
  FakePreferencesStore([Map<String, String>? initial])
    : values = <String, String>{...?initial};

  final Map<String, String> values;

  @override
  String? getString(String key) => values[key];

  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }
}

class FakeCatalogueRepository implements CatalogueRepository {
  FakeCatalogueRepository({
    this.services = const <ServiceCategory>[],
    this.areas = const <ServiceArea>[],
  });

  final List<ServiceCategory> services;
  final List<ServiceArea> areas;

  /// When set, the next loads fail with this error.
  Exception? error;

  @override
  Future<List<ServiceCategory>> getActiveServices({
    required int version,
  }) async {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
    return services;
  }

  @override
  Future<List<ServiceArea>> getActiveAreas({required int version}) async =>
      areas;
}

class FakeCatalogueDataSource implements CatalogueDataSource {
  FakeCatalogueDataSource(this.records, {this.error});

  final List<Object?> records;
  final Exception? error;
  int calls = 0;

  @override
  Future<List<Object?>> fetch(
    CatalogueList list, {
    required int version,
  }) async {
    calls++;
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
    return records;
  }
}

class FakeErrorReporter implements ErrorReporter {
  final List<Object> errors = <Object>[];

  @override
  void record(Object error, StackTrace? stack, {required bool fatal}) =>
      errors.add(error);
}

class FakeLocationService implements LocationService {
  const FakeLocationService({this.position, this.error});

  final GeoPosition? position;
  final Exception? error;

  @override
  Future<GeoPosition> currentPosition({bool isExact = false}) async =>
      position ?? (throw error ?? const LocationDeniedFailure('test'));
}

const ServiceArea padrauna = ServiceArea(
  id: 'padrauna',
  name: LocalizedText(<String, String>{'en': 'Padrauna', 'hi': 'पडरौना'}),
  zoneId: 'zone',
  aliases: <String>['Subhash Chowk'],
  pincodes: <String>['274304'],
  centroid: GeoPosition(26.9008, 83.9738),
  isActive: true,
);

const ServiceArea ramkola = ServiceArea(
  id: 'ramkola',
  name: LocalizedText(<String, String>{'en': 'Ramkola', 'hi': 'रामकोला'}),
  zoneId: 'zone',
  aliases: <String>[],
  pincodes: <String>['274305'],
  centroid: GeoPosition(26.9, 83.84),
  isActive: true,
);

const ServiceCategory plumber = ServiceCategory(
  id: 'plumber',
  name: LocalizedText(<String, String>{'en': 'Plumber', 'hi': 'प्लंबर'}),
  iconKey: 'plumber',
  keywords: <String>['nal'],
  sortOrder: 1,
  isActive: true,
);

class FakeAppConfigSource implements AppConfigSource {
  const FakeAppConfigSource([this.config = const AppConfig()]);

  final AppConfig config;

  @override
  Stream<AppConfig> watch() => Stream<AppConfig>.value(config);
}

/// Accepts the code 123456.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.user});

  AuthUser? user;
  final List<String> sentTo = <String>[];
  final StreamController<AuthUser?> _changes =
      StreamController<AuthUser?>.broadcast();

  @override
  Stream<AuthUser?> watchUser() async* {
    yield user;
    yield* _changes.stream;
  }

  void _emit(AuthUser? value) {
    user = value;
    _changes.add(value);
  }

  @override
  Future<CodeRequest> sendCode(
    String phone, {
    required String languageCode,
    CodeRequest? previous,
  }) async {
    sentTo.add(phone);
    return CodeRequest(phone: phone, verificationId: 'test');
  }

  @override
  Future<void> verifyCode(CodeRequest request, String code) async {
    if (code != '123456') {
      throw const WrongCodeFailure('test');
    }
    _emit(AuthUser(uid: 'u1', phone: request.phone));
  }

  @override
  Future<void> signOut() async => _emit(null);
}

class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.profile});

  UserProfile? profile;
  String? savedMode;
  final StreamController<UserProfile?> _changes =
      StreamController<UserProfile?>.broadcast();

  @override
  Stream<UserProfile?> watchProfile(String uid) async* {
    yield profile;
    yield* _changes.stream;
  }

  void _emit(UserProfile value) {
    profile = value;
    _changes.add(value);
  }

  @override
  Future<void> create({
    required String displayName,
    required String languageCode,
    required String activeMode,
    required int privacyVersion,
    required int termsVersion,
  }) async => _emit(
    UserProfile(
      uid: 'u1',
      displayName: displayName,
      isActive: true,
      privacyVersion: privacyVersion,
      termsVersion: termsVersion,
    ),
  );

  @override
  Future<void> acceptNotices({
    required String languageCode,
    required int privacyVersion,
    required int termsVersion,
  }) async => _emit(
    UserProfile(
      uid: 'u1',
      displayName: profile?.displayName ?? '',
      isActive: true,
      privacyVersion: privacyVersion,
      termsVersion: termsVersion,
    ),
  );

  /// Like the server: keeps every value that is not given.
  void change({
    String? displayName,
    String? homeAreaId,
    String? Function()? defaultAddressId,
    bool? marketingOptIn,
  }) {
    final UserProfile old = profile!;
    _emit(
      UserProfile(
        uid: old.uid,
        displayName: displayName ?? old.displayName,
        isActive: old.isActive,
        privacyVersion: old.privacyVersion,
        termsVersion: old.termsVersion,
        homeAreaId: homeAreaId ?? old.homeAreaId,
        defaultAddressId: defaultAddressId == null
            ? old.defaultAddressId
            : defaultAddressId(),
        marketingOptIn: marketingOptIn ?? old.marketingOptIn,
      ),
    );
  }

  @override
  Future<SaveStatus> updateDetails(
    String uid, {
    String? displayName,
    String? homeAreaId,
    bool? marketingOptIn,
  }) async {
    change(
      displayName: displayName,
      homeAreaId: homeAreaId,
      marketingOptIn: marketingOptIn,
    );
    return SaveStatus.saved;
  }

  @override
  Future<void> savePreferences(
    String uid, {
    required String languageCode,
    required String activeMode,
  }) async => savedMode = activeMode;
}

class FakeLegalRepository implements LegalRepository {
  const FakeLegalRepository();

  @override
  Future<LegalNotice> getNotice(String id) async =>
      LegalNotice(id: id, sections: const <LegalSection>[]);
}

class FakeAddressRepository implements AddressRepository {
  FakeAddressRepository({this.profiles, List<Address>? addresses})
    : addresses = <Address>[...?addresses];

  /// Holds the choice of the main address.
  final FakeProfileRepository? profiles;
  List<Address> addresses;

  /// When set, the next changes fail with this error.
  Exception? error;
  SaveStatus status = SaveStatus.saved;
  final StreamController<List<Address>> _changes =
      StreamController<List<Address>>.broadcast();

  @override
  Stream<List<Address>> watch(String uid) async* {
    yield addresses;
    yield* _changes.stream;
  }

  SaveStatus _finish(List<Address> value) {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
    addresses = value..sort((Address a, Address b) => a.id.compareTo(b.id));
    _changes.add(addresses);
    return status;
  }

  @override
  Future<SaveStatus> save(
    String uid,
    Address address, {
    required bool isMain,
  }) async {
    final SaveStatus result = _finish(<Address>[
      ...addresses.where((Address other) => other.id != address.id),
      address,
    ]);
    if (isMain) {
      profiles?.change(defaultAddressId: () => address.id);
    }
    return result;
  }

  @override
  Future<SaveStatus> setMain(String uid, String addressId) async {
    profiles?.change(defaultAddressId: () => addressId);
    return status;
  }

  @override
  Future<SaveStatus> delete(
    String uid,
    String addressId, {
    required String? nextMainId,
  }) async {
    final SaveStatus result = _finish(
      addresses.where((Address other) => other.id != addressId).toList(),
    );
    profiles?.change(defaultAddressId: () => nextMainId);
    return result;
  }
}

Address testAddress(String id, {String line1 = 'House 12'}) => Address(
  id: id,
  label: AddressLabel.home,
  line1: line1,
  landmark: '',
  areaId: 'padrauna',
  pincode: '274304',
);
