/// An Indian mobile number such as +919800000001.
class IndianPhone {
  const IndianPhone._(this.e164);

  final String e164;

  static const String _devanagariDigits = '०१२३४५६७८९';

  /// Accepts spaces, +91, 0 in front and Devanagari digits. Returns null when
  /// this cannot be an Indian mobile number.
  static IndianPhone? tryParse(String input) {
    String digits = toLatinDigits(input).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return RegExp(r'^[6-9][0-9]{9}$').hasMatch(digits)
        ? IndianPhone._('+91$digits')
        : null;
  }

  static String toLatinDigits(String input) => input.replaceAllMapped(
    RegExp('[$_devanagariDigits]'),
    (Match match) => _devanagariDigits.indexOf(match[0]!).toString(),
  );

  /// Shows a number as "+91 98000 00001".
  static String format(String e164) {
    final Match? match = RegExp(
      r'^\+91([0-9]{5})([0-9]{5})$',
    ).firstMatch(e164);
    return match == null ? e164 : '+91 ${match[1]} ${match[2]}';
  }
}
