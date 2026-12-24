/// Letters of any script, 2 to 60 characters. Digits and links are refused, so
/// nobody can publish a phone number as a name. The same rule is in
/// functions/src/users/profile.ts and firebase/firestore.rules.
bool isPersonName(String input) => RegExp(
  r"^[\p{L}\p{M}][\p{L}\p{M} .'\u200c\u200d-]{1,59}$",
  unicode: true,
).hasMatch(input.trim());
