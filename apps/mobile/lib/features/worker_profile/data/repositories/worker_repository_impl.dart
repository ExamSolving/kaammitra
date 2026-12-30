import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kaammitra_mobile/core/firebase/backend_client.dart';
import 'package:kaammitra_mobile/core/firebase/backend_error_mapper.dart';
import 'package:kaammitra_mobile/features/worker_profile/data/models/worker_payloads.dart';
import 'package:kaammitra_mobile/features/worker_profile/data/models/worker_profile_model.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/work_photo.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/working_hours.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/repositories/worker_repository.dart';

typedef _Snapshot = DocumentSnapshot<Map<String, dynamic>>;

class WorkerRepositoryImpl implements WorkerRepository {
  const WorkerRepositoryImpl(this._firestore, this._backend);

  /// Without an answer the normal registration opens.
  static const Duration _lookupTimeout = Duration(seconds: 6);

  /// A picture can take a while on a slow connection.
  static const Duration _uploadTimeout = Duration(minutes: 2);

  final FirebaseFirestore _firestore;
  final BackendClient _backend;

  DocumentReference<Map<String, dynamic>> _worker(String uid) =>
      _firestore.doc('workers/$uid');

  @override
  Stream<WorkerProfile?> watchProfile(String uid) => _worker(uid)
      .snapshots(includeMetadataChanges: true)
      // Offline, an unknown profile looks missing. Never treat that as "new".
      .where(
        (_Snapshot snapshot) =>
            snapshot.exists || !snapshot.metadata.isFromCache,
      )
      .map((_Snapshot snapshot) {
        final Map<String, dynamic>? data = snapshot.data();
        return data == null ? null : WorkerProfileModel.fromMap(uid, data);
      })
      .handleError(_rethrow);

  @override
  Stream<List<WorkPhoto>> watchPhotos(String uid) => _worker(uid)
      .collection('portfolio')
      .orderBy('sortOrder', descending: true)
      .snapshots()
      .map(
        (QuerySnapshot<Map<String, dynamic>> result) => <WorkPhoto>[
          for (final QueryDocumentSnapshot<Map<String, dynamic>> document
              in result.docs)
            WorkerProfileModel.photoFromMap(document.id, document.data()),
        ],
      )
      .handleError(_rethrow);

  @override
  Stream<WorkerReview> watchReview(String uid) => _worker(uid)
      .collection('private')
      .doc('status')
      .snapshots()
      .map(
        (_Snapshot snapshot) =>
            WorkerProfileModel.reviewFromMap(snapshot.data()),
      )
      .handleError(_rethrow);

  @override
  Future<String?> getWhatsappPhone(String uid) async {
    try {
      final _Snapshot snapshot = await _worker(
        uid,
      ).collection('private').doc('contact').get();
      final Object? phone = snapshot.data()?['whatsappPhone'];
      return phone is String ? phone : null;
    } on Object catch (error) {
      _rethrow(error);
    }
  }

  @override
  Future<bool> saveBasics({
    required String displayName,
    required List<SpokenLanguage> languages,
    required String? whatsappPhone,
  }) => _save(
    WorkerPayloads.basics(
      displayName: displayName,
      languages: languages,
      whatsappPhone: whatsappPhone,
    ),
  );

  @override
  Future<void> savePlan(String tier) => _save(WorkerPayloads.plan(tier));

  @override
  Future<bool> saveServices(List<String> serviceIds) =>
      _save(WorkerPayloads.services(serviceIds));

  @override
  Future<void> saveWork({
    required int experienceYears,
    required int? visitChargePaise,
    required int? startingPricePaise,
    required String about,
  }) => _save(
    WorkerPayloads.work(
      experienceYears: experienceYears,
      visitChargePaise: visitChargePaise,
      startingPricePaise: startingPricePaise,
      about: about,
    ),
  );

  @override
  Future<void> saveArea({required String areaId, required int radiusKm}) =>
      _save(WorkerPayloads.area(areaId: areaId, radiusKm: radiusKm));

  @override
  Future<void> saveHours(WorkingHours hours) =>
      _save(WorkerPayloads.hours(hours));

  @override
  Future<bool> saveProfilePhoto(Uint8List image, {required String requestId}) =>
      _savePhoto(<String, Object?>{
        'purpose': 'profile',
        'image': base64Encode(image),
      }, requestId);

  @override
  Future<void> addWorkPhoto(
    Uint8List image, {
    required String serviceId,
    required String requestId,
  }) => _savePhoto(<String, Object?>{
    'purpose': 'portfolio',
    'serviceId': serviceId,
    'image': base64Encode(image),
  }, requestId);

  @override
  Future<void> deleteWorkPhoto(String photoId) => _backend.call(
    'deleteWorkerPhoto',
    payload: <String, Object?>{'photoId': photoId},
  );

  @override
  Future<void> setAvailability(Availability value, {DateTime? availableFrom}) =>
      _backend.call(
        'setWorkerAvailability',
        payload: WorkerPayloads.availability(
          value,
          availableFrom: availableFrom,
        ),
      );

  @override
  Future<void> setPaused({required bool isPaused}) => _backend.call(
    'setWorkerAvailability',
    payload: <String, Object?>{'action': isPaused ? 'pause' : 'resume'},
  );

  @override
  Future<void> submit({required String languageCode}) => _backend.call(
    'submitWorkerProfile',
    payload: WorkerPayloads.submit(languageCode: languageCode),
  );

  @override
  Future<PreparedProfile?> getPrepared(String phone) async {
    try {
      final _Snapshot snapshot = await _firestore
          .doc('assisted_drafts/$phone')
          .get()
          .timeout(_lookupTimeout);
      final Map<String, dynamic>? data = snapshot.data();
      return data == null
          ? null
          : WorkerProfileModel.preparedFromMap(data, now: DateTime.now());
    } on Object catch (error) {
      _rethrow(error);
    }
  }

  @override
  Future<void> claimPrepared() => _backend.call('claimAssistedDraft');

  @override
  Future<void> appeal(String note) => _backend.call(
    'requestReinstatement',
    payload: WorkerPayloads.appeal(note),
  );

  Future<bool> _save(Map<String, Object?> payload) async {
    final Map<String, Object?> result = await _backend.call(
      'saveWorkerProfile',
      payload: payload,
    );
    return result['isPending'] == true;
  }

  Future<bool> _savePhoto(
    Map<String, Object?> payload,
    String requestId,
  ) async {
    final Map<String, Object?> result = await _backend.call(
      'saveWorkerPhoto',
      payload: payload,
      requestId: requestId,
      timeout: _uploadTimeout,
    );
    return result['isPending'] == true;
  }

  static Never _rethrow(Object error) => throw error is FirebaseException
      ? mapBackendError(status: error.code)
      : error;
}
