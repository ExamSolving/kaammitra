/// A profile that staff wrote down together with the worker. It becomes the
/// worker's own draft after the login with this phone number.
class PreparedProfile {
  const PreparedProfile({required this.displayName, required this.serviceIds});

  final String displayName;
  final List<String> serviceIds;
}
