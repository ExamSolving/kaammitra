class WorkPhoto {
  const WorkPhoto({
    required this.id,
    required this.path,
    required this.thumbPath,
    required this.serviceId,
    this.isHidden = false,
  });

  final String id;
  final String path;
  final String thumbPath;
  final String serviceId;

  /// More photos than the plan shows. It comes back with a larger plan.
  final bool isHidden;
}
