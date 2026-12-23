import 'package:intl/intl.dart';

/// Formats whole paise as rupees. Money is never stored as a decimal.
String formatPaise(int paise) {
  final bool hasPaise = paise % 100 != 0;
  return NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: hasPaise ? 2 : 0,
  ).format(paise / 100);
}
