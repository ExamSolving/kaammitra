import 'dart:async';

import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/auth_user.dart';
import 'package:kaammitra_mobile/features/auth/domain/entities/user_profile.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:kaammitra_mobile/features/auth/domain/repositories/profile_repository.dart';
import 'package:kaammitra_mobile/features/catalogue/data/data_sources/catalogue_data_source.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/repositories/catalogue_repository.dart';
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
  FakeCatalogueRepository({this.services = const <ServiceCategory>[]});

  final List<ServiceCategory> services;

  /// When set, the next loads fail with this error.
  Exception? error;

  @override
  Future<List<ServiceCategory>> getActiveServices() async {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
    return services;
  }
}

class FakeCatalogueDataSource implements CatalogueDataSource {
  FakeCatalogueDataSource(this.records);

  final List<Object?> records;

  @override
  Future<List<Object?>> fetchServices() async => records;
}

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
