/// Somebody who proved that they own a phone number.
class AuthUser {
  const AuthUser({required this.uid, required this.phone});

  final String uid;
  final String phone;

  @override
  bool operator ==(Object other) =>
      other is AuthUser && other.uid == uid && other.phone == phone;

  @override
  int get hashCode => Object.hash(uid, phone);
}
