/// A photo of finished work.
class WorkerPhoto {
  const WorkerPhoto({
    required this.id,
    required this.path,
    required this.thumbPath,
    required this.serviceId,
  });

  final String id;
  final String path;
  final String thumbPath;
  final String serviceId;
}

enum ContactChannel { call, whatsapp }

class WorkerContact {
  const WorkerContact({required this.phone, this.whatsappPhone});

  /// Written like +919876543210.
  final String phone;
  final String? whatsappPhone;
}

/// A worker that the customer wants to find again.
class SavedWorker {
  const SavedWorker({required this.workerId, required this.name});

  final String workerId;

  /// The name when it was saved. It stays when the worker is not listed.
  final String name;
}
