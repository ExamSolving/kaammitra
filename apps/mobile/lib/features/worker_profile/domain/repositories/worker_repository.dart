import 'dart:typed_data';

import 'package:kaammitra_mobile/features/worker_profile/domain/entities/prepared_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/work_photo.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_profile.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/worker_review.dart';
import 'package:kaammitra_mobile/features/worker_profile/domain/entities/working_hours.dart';

/// Every method throws an `AppFailure` on error. All changes go through the
/// backend. Methods that change reviewed parts return true when the change
/// waits for staff.
abstract interface class WorkerRepository {
  /// Emits null only when the server confirms that no profile exists.
  Stream<WorkerProfile?> watchProfile(String uid);

  Stream<List<WorkPhoto>> watchPhotos(String uid);

  Stream<WorkerReview> watchReview(String uid);

  /// The WhatsApp number. Null when the worker does not use WhatsApp.
  Future<String?> getWhatsappPhone(String uid);

  /// The first call creates the profile.
  Future<bool> saveBasics({
    required String displayName,
    required List<SpokenLanguage> languages,
    required String? whatsappPhone,
  });

  /// Only a wish until it is paid.
  Future<void> savePlan(String tier);

  Future<bool> saveServices(List<String> serviceIds);

  Future<void> saveWork({
    required int experienceYears,
    required int? visitChargePaise,
    required int? startingPricePaise,
    required String about,
  });

  Future<void> saveArea({required String areaId, required int radiusKm});

  Future<void> saveHours(WorkingHours hours);

  /// Use the same [requestId] when trying the same picture again.
  Future<bool> saveProfilePhoto(Uint8List image, {required String requestId});

  Future<void> addWorkPhoto(
    Uint8List image, {
    required String serviceId,
    required String requestId,
  });

  Future<void> deleteWorkPhoto(String photoId);

  Future<void> setAvailability(Availability value, {DateTime? availableFrom});

  /// Hides the worker from search, or shows them again.
  Future<void> setPaused({required bool isPaused});

  /// Sends the profile to staff. The worker must have agreed.
  Future<void> submit({required String languageCode});

  /// A profile that staff prepared for this phone number, or null.
  Future<PreparedProfile?> getPrepared(String phone);

  /// Turns the prepared profile into the worker's own draft.
  Future<void> claimPrepared();

  /// Asks staff to look at a suspension again.
  Future<void> appeal(String note);
}
