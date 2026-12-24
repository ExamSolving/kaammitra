/// Tells the backend where push messages for a person can be sent.
abstract interface class DeviceRepository {
  Future<void> save(
    String uid, {
    required String deviceId,
    required String token,
  });

  Future<void> remove(String uid, String deviceId);
}
