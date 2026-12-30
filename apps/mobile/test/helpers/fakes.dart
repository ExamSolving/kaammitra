import 'dart:async';
import 'dart:typed_data';

import 'package:kaammitra_mobile/core/config/app_config.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/errors/error_reporter.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/core/services/checkout_service.dart';
import 'package:kaammitra_mobile/core/services/connection_service.dart';
import 'package:kaammitra_mobile/core/services/link_opener.dart';
import 'package:kaammitra_mobile/core/services/location_service.dart';
import 'package:kaammitra_mobile/core/services/photo_picker.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';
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
import 'package:kaammitra_mobile/features/discovery/domain/entities/listed_worker.dart';
import 'package:kaammitra_mobile/features/discovery/domain/entities/worker_details.dart';
import 'package:kaammitra_mobile/features/discovery/domain/repositories/discovery_repository.dart';
import 'package:kaammitra_mobile/features/discovery/domain/repositories/saved_worker_repository.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/booking.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/enquiry_draft.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/job_contact.dart';
import 'package:kaammitra_mobile/features/jobs/domain/entities/live_location.dart';
import 'package:kaammitra_mobile/features/jobs/domain/repositories/job_repository.dart';
import 'package:kaammitra_mobile/features/legal/domain/entities/legal_notice.dart';
import 'package:kaammitra_mobile/features/legal/domain/repositories/legal_repository.dart';
import 'package:kaammitra_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:kaammitra_mobile/features/notifications/domain/repositories/device_repository.dart';
import 'package:kaammitra_mobile/features/notifications/domain/repositories/notification_repository.dart';
import 'package:kaammitra_mobile/features/reviews/domain/entities/review.dart';
import 'package:kaammitra_mobile/features/reviews/domain/repositories/review_repository.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/account_deletion.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/report.dart';
import 'package:kaammitra_mobile/features/support/domain/entities/support_ticket.dart';
import 'package:kaammitra_mobile/features/support/domain/repositories/support_repository.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/entities/entitlement.dart';
import 'package:kaammitra_mobile/features/worker_plan/domain/repositories/plan_repository.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/work_photo.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/working_hours.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/repositories/worker_repository.dart';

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
  const FakeLocationService({this.position, this.error, this.moves});

  final StreamController<GeoPosition>? moves;

  final GeoPosition? position;
  final Exception? error;

  @override
  Future<GeoPosition> currentPosition({bool isExact = false}) async =>
      position ?? (throw error ?? const LocationDeniedFailure('test'));

  @override
  Stream<GeoPosition> watchPosition() =>
      moves?.stream ?? const Stream<GeoPosition>.empty();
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

class FakePlanRepository implements PlanRepository {
  FakePlanRepository([this.entitlement]);

  final Entitlement? entitlement;
  final List<String> ordered = <String>[];
  final List<CheckoutProof?> proofs = <CheckoutProof?>[];
  PlanPayment payment = PlanPayment.paid;

  /// When set, the last step fails after the money was paid.
  Exception? finishError;

  @override
  Future<CheckoutOrder> createOrder(String planId) async {
    ordered.add(planId);
    return const CheckoutOrder(
      paymentId: 'payment1',
      orderId: 'order_1',
      keyId: 'rzp_test_x',
      amountPaise: 9900,
    );
  }

  @override
  Future<PlanPayment> finishPayment(
    String paymentId,
    CheckoutProof? proof,
  ) async {
    proofs.add(proof);
    if (finishError case final Exception error) {
      throw error;
    }
    return payment;
  }

  @override
  Stream<Entitlement?> watchEntitlement(String uid) =>
      Stream<Entitlement?>.value(entitlement);
}

class FakeCheckoutService implements CheckoutService {
  /// Null when the person closes the window.
  CheckoutProof? proof = const CheckoutProof(
    paymentId: 'pay_1',
    signature: 'signed',
  );

  @override
  Future<CheckoutProof?> pay(
    CheckoutOrder order, {
    required String description,
    required String? phone,
  }) async => proof;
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

/// Gives the same small picture every time.
class FakePhotoPicker implements PhotoPicker {
  FakePhotoPicker({this.lostFor});

  /// The picture that was taken before the phone closed the app.
  String? lostFor;

  static final Uint8List image = Uint8List.fromList(<int>[1, 2, 3]);

  @override
  Future<Uint8List?> pick(
    PhotoSource source, {
    required String purpose,
  }) async => image;

  @override
  Future<Uint8List?> recover({required String purpose}) async {
    if (lostFor != purpose) {
      return null;
    }
    lostFor = null;
    return image;
  }
}

class FakeWorkerRepository implements WorkerRepository {
  FakeWorkerRepository({this.profile});

  WorkerProfile? profile;
  List<WorkPhoto> photos = <WorkPhoto>[];
  WorkerReview review = const WorkerReview();
  String? whatsappPhone;

  /// When set, the next changes fail with this error.
  Exception? error;
  final List<String> photoRequests = <String>[];

  final StreamController<WorkerProfile?> _profiles =
      StreamController<WorkerProfile?>.broadcast();
  final StreamController<List<WorkPhoto>> _photos =
      StreamController<List<WorkPhoto>>.broadcast();

  @override
  Stream<WorkerProfile?> watchProfile(String uid) async* {
    yield profile;
    yield* _profiles.stream;
  }

  @override
  Stream<List<WorkPhoto>> watchPhotos(String uid) async* {
    yield photos;
    yield* _photos.stream;
  }

  @override
  Stream<WorkerReview> watchReview(String uid) =>
      Stream<WorkerReview>.value(review);

  PreparedProfile? prepared;
  String? appealNote;

  @override
  Future<PreparedProfile?> getPrepared(String phone) async => prepared;

  @override
  Future<void> savePlan(String tier) => _change(chosenTier: tier);

  @override
  Future<void> claimPrepared() => _change(
    displayName: prepared?.displayName,
    serviceIds: prepared?.serviceIds,
    experienceYears: 8,
    homeAreaId: 'padrauna',
    radiusKm: 5,
  );

  @override
  Future<void> appeal(String note) async {
    appealNote = note;
  }

  @override
  Future<String?> getWhatsappPhone(String uid) async => whatsappPhone;

  /// As if the server sent another version.
  void change(WorkerProfile value) => _profiles.add(profile = value);

  /// Like the server, the change is seen before the answer arrives.
  Future<void> _change({
    String? displayName,
    String? photoPath,
    String? about,
    List<String>? serviceIds,
    int? experienceYears,
    String? homeAreaId,
    int? radiusKm,
    WorkingHours? workingHours,
    Availability? availability,
    DateTime? availableFrom,
    Verification? verification,
    bool? isPaused,
    String? chosenTier,
  }) async {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
    final WorkerProfile? old = profile;
    profile = WorkerProfile(
      chosenTier: chosenTier ?? old?.chosenTier ?? 'free',
      uid: 'u1',
      displayName: displayName ?? old?.displayName ?? '',
      photoPath: photoPath ?? old?.photoPath,
      about: about ?? old?.about ?? '',
      serviceIds: serviceIds ?? old?.serviceIds ?? const <String>[],
      experienceYears: experienceYears ?? old?.experienceYears,
      languages: const <SpokenLanguage>[SpokenLanguage.hi],
      homeAreaId: homeAreaId ?? old?.homeAreaId,
      radiusKm: radiusKm ?? old?.radiusKm,
      workingHours: workingHours ?? old?.workingHours ?? const WorkingHours(),
      availability: availability ?? old?.availability ?? Availability.available,
      availableFrom: availableFrom,
      verification: verification ?? old?.verification ?? Verification.draft,
      isPaused: isPaused ?? old?.isPaused ?? false,
      // Returning after a suspension is the same action as after a pause.
      isBlocked: isPaused == null && (old?.isBlocked ?? false),
    );
    _profiles.add(profile);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  @override
  Future<bool> saveBasics({
    required String displayName,
    required List<SpokenLanguage> languages,
    required String? whatsappPhone,
  }) async {
    await _change(displayName: displayName);
    this.whatsappPhone = whatsappPhone;
    return false;
  }

  @override
  Future<bool> saveServices(List<String> serviceIds) async {
    await _change(serviceIds: serviceIds);
    return false;
  }

  @override
  Future<void> saveWork({
    required int experienceYears,
    required int? visitChargePaise,
    required int? startingPricePaise,
    required String about,
  }) => _change(experienceYears: experienceYears, about: about);

  @override
  Future<void> saveArea({required String areaId, required int radiusKm}) =>
      _change(homeAreaId: areaId, radiusKm: radiusKm);

  @override
  Future<void> saveHours(WorkingHours hours) => _change(workingHours: hours);

  @override
  Future<bool> saveProfilePhoto(
    Uint8List image, {
    required String requestId,
  }) async {
    photoRequests.add(requestId);
    await _change(photoPath: 'workers/u1/profile/$requestId.jpg');
    return false;
  }

  @override
  Future<void> addWorkPhoto(
    Uint8List image, {
    required String serviceId,
    required String requestId,
  }) async {
    photoRequests.add(requestId);
    await _change();
    photos = <WorkPhoto>[
      WorkPhoto(
        id: requestId,
        path: requestId,
        thumbPath: requestId,
        serviceId: serviceId,
      ),
      ...photos,
    ];
    _photos.add(photos);
  }

  @override
  Future<void> deleteWorkPhoto(String photoId) async {
    photos = photos.where((WorkPhoto photo) => photo.id != photoId).toList();
    _photos.add(photos);
  }

  @override
  Future<void> setAvailability(Availability value, {DateTime? availableFrom}) =>
      _change(availability: value, availableFrom: availableFrom);

  @override
  Future<void> setPaused({required bool isPaused}) =>
      _change(isPaused: isPaused);

  @override
  Future<void> submit({required String languageCode}) =>
      _change(verification: Verification.submitted);
}

const ListedWorker ramesh = ListedWorker(
  id: 'ramesh',
  displayName: 'Ramesh Kumar',
  serviceIds: <String>['plumber'],
  experienceYears: 12,
  languages: <String>['hi'],
  startingPricePaise: 15000,
  areaName: LocalizedText(<String, String>{'en': 'Padrauna'}),
  position: GeoPosition(26.9008, 83.9738),
  radiusKm: 5,
  hours: <int, OpenHours>{
    1: (from: 540, to: 1140),
    2: (from: 540, to: 1140),
    7: (from: 600, to: 840),
  },
  isVerified: true,
  hasWhatsapp: true,
);

const ListedWorker sunil = ListedWorker(
  id: 'sunil',
  displayName: 'Sunil Yadav',
  serviceIds: <String>['plumber'],
  experienceYears: 2,
  position: GeoPosition(26.9, 83.84),
  availability: WorkerAvailability.busy,
  isVerified: true,
);

class FakeDiscoveryRepository implements DiscoveryRepository {
  FakeDiscoveryRepository([this.workers = const <ListedWorker>[]]);

  List<ListedWorker> workers;
  List<WorkerPhoto> photos = <WorkerPhoto>[];

  /// When set, the next calls fail with this error.
  Exception? error;
  int searches = 0;
  final List<(String, ContactChannel)> contacts = <(String, ContactChannel)>[];

  void _check() {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<WorkerPage> search({
    required String areaId,
    String? serviceId,
    Object? after,
    int pageSize = 20,
  }) async {
    _check();
    searches++;
    final int start = after is int ? after : 0;
    final List<ListedWorker> found = workers
        .where(
          (ListedWorker worker) =>
              serviceId == null || worker.serviceIds.contains(serviceId),
        )
        .toList();
    final int end = start + pageSize;
    return WorkerPage(
      workers: found.skip(start).take(pageSize).toList(),
      next: end < found.length ? end : null,
    );
  }

  @override
  Future<ListedWorker?> getWorker(String workerId) async =>
      workers.where((ListedWorker worker) => worker.id == workerId).firstOrNull;

  @override
  Future<List<WorkerPhoto>> getPhotos(String workerId) async => photos;

  @override
  Future<WorkerContact> getContact(
    String workerId,
    ContactChannel channel,
  ) async {
    _check();
    contacts.add((workerId, channel));
    return const WorkerContact(
      phone: '+919800000002',
      whatsappPhone: '+919800000003',
    );
  }
}

class FakeSavedWorkerRepository implements SavedWorkerRepository {
  List<SavedWorker> saved = <SavedWorker>[];
  final StreamController<List<SavedWorker>> _changes =
      StreamController<List<SavedWorker>>.broadcast();

  @override
  Stream<List<SavedWorker>> watch(String uid) async* {
    yield saved;
    yield* _changes.stream;
  }

  SaveStatus _set(List<SavedWorker> value) {
    saved = value;
    _changes.add(value);
    return SaveStatus.saved;
  }

  @override
  Future<SaveStatus> add(String uid, ListedWorker worker) async =>
      _set(<SavedWorker>[
        SavedWorker(workerId: worker.id, name: worker.displayName),
        ...saved,
      ]);

  @override
  Future<SaveStatus> remove(String uid, String workerId) async => _set(
    saved.where((SavedWorker item) => item.workerId != workerId).toList(),
  );
}

class FakeConnectionService implements ConnectionService {
  final StreamController<bool> changes = StreamController<bool>.broadcast();

  @override
  Stream<bool> watch() => changes.stream;
}

class FakeLinkOpener implements LinkOpener {
  bool canOpen = true;
  final List<String> opened = <String>[];

  @override
  Future<bool> call(String phone) async {
    opened.add('call $phone');
    return canOpen;
  }

  @override
  Future<bool> whatsapp(String phone, {required String text}) async {
    opened.add('whatsapp $phone $text');
    return canOpen;
  }

  @override
  Future<bool> directions(GeoPosition place) async {
    opened.add('directions ${place.latitude}');
    return canOpen;
  }

  @override
  Future<bool> store() async {
    opened.add('store');
    return canOpen;
  }
}

class FakePushService implements PushService {
  FakePushService({
    this.allowed = true,
    this.grantsPermission = true,
    this.tokenError,
  });

  bool allowed;
  final bool grantsPermission;
  Exception? tokenError;
  bool openedSettings = false;
  int _address = 1;
  final StreamController<PushTap> tapped = StreamController<PushTap>();

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<bool> requestPermission() async => allowed = grantsPermission;

  @override
  Future<void> openPhoneSettings() async => openedSettings = true;

  @override
  Future<String?> token() async =>
      tokenError == null ? 'address-$_address' : throw tokenError!;

  @override
  Stream<String> tokenChanges() => const Stream<String>.empty();

  @override
  Future<void> deleteToken() async => _address++;

  @override
  Stream<PushTap> taps() => tapped.stream;

  final StreamController<PushMessage> arrived = StreamController<PushMessage>();
  int signals = 0;
  final Set<String> cleared = <String>{};

  @override
  Stream<PushMessage> arrivals() => arrived.stream;

  final List<PushMessage> shown = <PushMessage>[];

  @override
  Future<bool> show(PushMessage message) async {
    if (allowed) {
      shown.add(message);
    }
    return allowed;
  }

  @override
  Future<void> signal() async => signals++;

  @override
  Future<void> clear(Iterable<String> notificationIds) async =>
      cleared.addAll(notificationIds);
}

/// The address for messages by person.
class FakeDeviceRepository implements DeviceRepository {
  final Map<String, String> tokens = <String, String>{};
  final Set<String> deviceIds = <String>{};
  Exception? error;

  @override
  Future<void> save(
    String uid, {
    required String deviceId,
    required String token,
  }) async {
    deviceIds.add(deviceId);
    tokens[uid] = token;
  }

  @override
  Future<void> remove(String uid, String deviceId) async {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
    tokens.remove(uid);
  }
}

class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository([this.items = const <AppNotification>[]]);

  List<AppNotification> items;
  final StreamController<List<AppNotification>> _changes =
      StreamController<List<AppNotification>>.broadcast();

  void add(AppNotification item) => _emit(<AppNotification>[item, ...items]);

  void _emit(List<AppNotification> next) {
    items = next;
    _changes.add(next);
  }

  /// When set, deleting fails with this error.
  Exception? error;

  @override
  Future<void> delete(String uid, Iterable<String> notificationIds) async {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
    _emit(<AppNotification>[
      for (final AppNotification item in items)
        if (!notificationIds.contains(item.id)) item,
    ]);
  }

  @override
  Stream<List<AppNotification>> watch(String uid) async* {
    yield items;
    yield* _changes.stream;
  }

  @override
  Future<void> markRead(String uid, Iterable<String> notificationIds) async =>
      _emit(<AppNotification>[
        for (final AppNotification item in items)
          AppNotification(
            id: item.id,
            title: item.title,
            body: item.body,
            kind: item.kind,
            targetId: item.targetId,
            createdAt: item.createdAt,
            isRead: item.isRead || notificationIds.contains(item.id),
          ),
      ]);
}

Enquiry testEnquiry({
  String id = 'enquiry1',
  EnquiryStatus status = EnquiryStatus.pending,
  DateTime? expiresAt,
  DeclineReason? declineReason,
  BookingStatus? bookingStatus,
  bool isUrgent = false,
}) {
  final DateTime now = DateTime.now();
  return Enquiry(
    id: id,
    customerId: 'anita',
    workerId: 'ramesh',
    customerName: 'Anita',
    workerName: 'Ramesh Kumar',
    serviceId: 'plumber',
    areaId: 'padrauna',
    description: 'The kitchen tap is leaking.',
    day: DateTime(now.year, now.month, now.day + 1),
    slot: TimeSlot.morning,
    status: status,
    expiresAt: expiresAt ?? now.add(const Duration(hours: 5)),
    declineReason: declineReason,
    bookingStatus: bookingStatus,
    isUrgent: isUrgent,
  );
}

/// Both sides see the same enquiries, like on the server.
class FakeJobRepository implements JobRepository {
  FakeJobRepository([this.items = const <Enquiry>[]]);

  List<Enquiry> items;
  final List<EnquiryDraft> drafts = <EnquiryDraft>[];
  final List<String> requests = <String>[];
  CancelReason? cancelReason;

  /// The accepted work. A new one appears when the worker accepts.
  Booking? booking;
  String? disputeNote;

  /// When set, the next changes fail with this error.
  Exception? error;
  bool isExisting = false;
  final StreamController<List<Enquiry>> _changes =
      StreamController<List<Enquiry>>.broadcast();

  void _check() {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
  }

  void _emit(List<Enquiry> value) {
    items = value;
    _changes.add(value);
  }

  Stream<List<Enquiry>> _watch() async* {
    yield items;
    yield* _changes.stream;
  }

  @override
  Stream<List<Enquiry>> watchSent(String uid) => _watch();

  @override
  Stream<List<Enquiry>> watchReceived(String uid) => _watch();

  @override
  Stream<Enquiry?> watchEnquiry(String id) => _watch().map(
    (List<Enquiry> all) =>
        all.where((Enquiry item) => item.id == id).firstOrNull,
  );

  LiveLocation? live;
  final StreamController<LiveLocation?> _live =
      StreamController<LiveLocation?>.broadcast();

  @override
  Stream<LiveLocation?> watchLiveLocation(String id) async* {
    yield live;
    yield* _live.stream;
  }

  @override
  Future<void> shareLocation(
    Enquiry enquiry,
    GeoPosition position, {
    required DateTime until,
  }) async {
    _check();
    _live.add(
      live = LiveLocation(
        position: position,
        updatedAt: DateTime(2027, 5, 1, 10, 5),
        until: until,
      ),
    );
  }

  @override
  Future<void> stopSharing(String id) async => _live.add(live = null);

  /// A phone may know only the address in words.
  bool hasPosition = true;

  @override
  Future<JobContact?> getContact(String id) async => JobContact(
    customerPhone: '+919800000001',
    workerPhone: '+919800000002',
    line1: 'House 12',
    landmark: '',
    pincode: '274304',
    position: hasPosition ? const GeoPosition(26.9, 83.97) : null,
  );

  @override
  Future<String> savePhoto(Uint8List image, {required String requestId}) async {
    _check();
    return requestId;
  }

  @override
  Future<({String id, bool isExisting})> send(
    EnquiryDraft draft, {
    required String requestId,
  }) async {
    requests.add(requestId);
    _check();
    drafts.add(draft);
    _emit(<Enquiry>[testEnquiry(), ...items]);
    return (id: 'enquiry1', isExisting: isExisting);
  }

  Future<void> _set(
    String id,
    EnquiryStatus status, [
    DeclineReason? reason,
  ]) async {
    _check();
    _emit(<Enquiry>[
      for (final Enquiry item in items)
        item.id == id
            ? testEnquiry(id: id, status: status, declineReason: reason)
            : item,
    ]);
  }

  @override
  Future<void> accept(String id) {
    booking = testBooking();
    return _setBooking(booking!);
  }

  @override
  Future<void> decline(String id, DeclineReason reason) =>
      _set(id, EnquiryStatus.declined, reason);

  @override
  Future<void> cancel(String id, CancelReason reason) {
    cancelReason = reason;
    return _set(id, EnquiryStatus.cancelled);
  }

  @override
  Stream<Booking?> watchBooking(String id) =>
      _watch().map((List<Enquiry> all) => booking);

  Future<void> _setBooking(Booking value) async {
    _check();
    booking = value;
    _emit(<Enquiry>[
      testEnquiry(status: EnquiryStatus.accepted, bookingStatus: value.status),
    ]);
  }

  /// What the server does after a review.
  Future<void> markReviewed() => _setBooking(
    testBooking(status: BookingStatus.completed, reviewId: 'enquiry1'),
  );

  @override
  Future<void> startWork(String id) =>
      _setBooking(testBooking(status: BookingStatus.inProgress));

  @override
  Future<void> finishWork(String id, {required int? finalAmountPaise}) =>
      _setBooking(
        testBooking(
          status: BookingStatus.awaitingConfirmation,
          finalAmountPaise: finalAmountPaise,
        ),
      );

  @override
  Future<void> confirmWork(String id) =>
      _setBooking(testBooking(status: BookingStatus.completed));

  @override
  Future<void> dispute(
    String id,
    DisputeReason reason, {
    required String note,
  }) {
    disputeNote = note;
    return _setBooking(
      testBooking(status: BookingStatus.disputed, disputeReason: reason),
    );
  }

  @override
  Future<void> proposeTime(String id, DateTime day, TimeSlot slot) =>
      _setBooking(
        testBooking(
          proposal: TimeProposal(
            day: day,
            slot: slot,
            by: BookingSide.customer,
          ),
        ),
      );

  @override
  Future<void> answerProposal(String id, {required bool isAccepted}) =>
      _setBooking(
        testBooking(slot: isAccepted ? booking?.proposal?.slot : null),
      );

  @override
  Future<void> cancelBooking(String id, BookingCancelReason reason) =>
      _setBooking(
        testBooking(status: BookingStatus.cancelled, cancelReason: reason),
      );
}

/// Work for tomorrow, or for [day].
Booking testBooking({
  BookingStatus status = BookingStatus.confirmed,
  DateTime? day,
  TimeSlot? slot,
  TimeProposal? proposal,
  BookingCancelReason? cancelReason,
  DisputeReason? disputeReason,
  int? finalAmountPaise,
  DateTime? completedAt,
  String? reviewId,
  BookingSide? cancelledBy,
  bool isDecidedByStaff = false,
}) {
  final DateTime now = DateTime.now();
  return Booking(
    id: 'enquiry1',
    status: status,
    day: day ?? DateTime(now.year, now.month, now.day + 1),
    slot: slot ?? TimeSlot.morning,
    agreedAt: now,
    autoCompleteAt: now.add(const Duration(days: 3)),
    proposal: proposal,
    cancelReason: cancelReason,
    disputeReason: disputeReason,
    finalAmountPaise: finalAmountPaise,
    completedAt:
        completedAt ?? (status == BookingStatus.completed ? now : null),
    reviewId: reviewId,
    cancelledBy: cancelledBy,
    isDecidedByStaff: isDecidedByStaff,
  );
}

class FakeReviewRepository implements ReviewRepository {
  FakeReviewRepository([this.items = const <Review>[]]);

  List<Review> items;
  final List<ReviewDraft> drafts = <ReviewDraft>[];
  final List<String> requests = <String>[];
  final List<(String, String)> replies = <(String, String)>[];

  /// What the customer of this phone wrote.
  Review? own;

  /// The state that a sent review gets.
  ReviewStatus result = ReviewStatus.published;
  Exception? error;

  void _check() {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<ReviewPage> getPage(
    String workerId, {
    int? stars,
    Object? after,
    int pageSize = 10,
  }) async {
    _check();
    final List<Review> rest = items
        .where((Review item) => stars == null || item.stars == stars)
        .skip(after is int ? after : 0)
        .toList();
    return ReviewPage(
      reviews: rest.take(pageSize).toList(),
      next: rest.length > pageSize
          ? (after is int ? after : 0) + pageSize
          : null,
    );
  }

  @override
  Stream<Review?> watchOwn(String id) => Stream<Review?>.value(own);

  @override
  Future<ReviewStatus> submit(
    ReviewDraft draft, {
    required String requestId,
  }) async {
    requests.add(requestId);
    _check();
    drafts.add(draft);
    return result;
  }

  @override
  Future<void> reply(String id, String text) async {
    _check();
    replies.add((id, text));
    items = <Review>[
      for (final Review item in items)
        item.id == id ? testReview(id: id, reply: text) : item,
    ];
  }
}

Review testReview({
  String id = 'enquiry1',
  int stars = 5,
  String comment = 'Quick and clean work',
  String? reply,
  ReviewStatus status = ReviewStatus.published,
  RemoveReason? removeReason,
  DateTime? editableUntil,
}) => Review(
  id: id,
  customerName: 'Anita',
  stars: stars,
  createdAt: DateTime(2026, 12, 20),
  tags: stars >= ReviewRules.goodFrom
      ? const <ReviewTag>[ReviewTag.onTime]
      : const <ReviewTag>[ReviewTag.late],
  comment: comment,
  reply: reply,
  canReply: reply == null,
  status: status,
  removeReason: removeReason,
  editableUntil: editableUntil,
);

class FakeSupportRepository implements SupportRepository {
  FakeSupportRepository({
    this.blocked = const <BlockedPerson>[],
    this.tickets = const <SupportTicket>[],
    this.messages = const <SupportMessage>[],
    this.deletion,
  });

  List<BlockedPerson> blocked;
  List<SupportTicket> tickets;
  List<SupportMessage> messages;
  AccountDeletion? deletion;
  final List<ReportDraft> reports = <ReportDraft>[];
  final List<String> requests = <String>[];

  /// When set, the next changes fail with this error.
  Exception? error;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  void _change(void Function() change) {
    final Exception? failure = error;
    if (failure != null) {
      throw failure;
    }
    change();
    _changes.add(null);
  }

  @override
  Future<void> report(ReportDraft draft, {required String requestId}) async {
    requests.add(requestId);
    _change(() => reports.add(draft));
  }

  @override
  Future<void> setBlocked(String personId, {required bool isBlocked}) async =>
      _change(
        () => blocked = <BlockedPerson>[
          for (final BlockedPerson person in blocked)
            if (person.uid != personId) person,
          if (isBlocked) BlockedPerson(uid: personId, name: 'Ramesh Kumar'),
        ],
      );

  @override
  Stream<List<BlockedPerson>> watchBlocked(String uid) => _watch(() => blocked);

  @override
  Stream<List<SupportTicket>> watchTickets(String uid) => _watch(() => tickets);

  @override
  Stream<List<SupportMessage>> watchMessages(String uid, String ticketId) =>
      _watch(() => messages);

  @override
  Future<String> ask(
    SupportCategory category,
    String text, {
    required String requestId,
  }) async {
    requests.add(requestId);
    _change(() {
      tickets = <SupportTicket>[
        testTicket(category: category, firstText: text),
        ...tickets,
      ];
      messages = <SupportMessage>[
        SupportMessage(text: text, isFromTeam: false, at: DateTime(2027)),
      ];
    });
    return 't1';
  }

  @override
  Future<void> reply(
    String ticketId,
    String text, {
    required String requestId,
  }) async {
    requests.add(requestId);
    _change(
      () => messages = <SupportMessage>[
        ...messages,
        SupportMessage(text: text, isFromTeam: false, at: DateTime(2027, 2)),
      ],
    );
  }

  @override
  Future<void> close(String ticketId) async => _change(
    () => tickets = <SupportTicket>[testTicket(status: SupportStatus.resolved)],
  );

  @override
  Stream<AccountDeletion?> watchDeletion(String uid) => _watch(() => deletion);

  @override
  Future<void> requestDeletion() async => _change(
    () => deletion = AccountDeletion(scheduledFor: DateTime(2027, 1, 22)),
  );

  @override
  Future<void> cancelDeletion() async => _change(() => deletion = null);
}

SupportTicket testTicket({
  SupportCategory category = SupportCategory.app,
  String firstText = 'The app closes by itself',
  SupportStatus status = SupportStatus.open,
}) => SupportTicket(
  id: 't1',
  number: 'KM-1001',
  category: category,
  firstText: firstText,
  status: status,
  createdAt: DateTime(2027),
);
