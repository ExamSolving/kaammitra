import 'package:flutter/foundation.dart';

/// Text stored once per language, for example a service name.
@immutable
class LocalizedText {
  const LocalizedText(this.values);

  /// Ignores anything that is not text.
  factory LocalizedText.fromMap(Map<Object?, Object?> source) {
    final Map<String, String> values = <String, String>{};
    source.forEach((Object? language, Object? text) {
      if (language is String && text is String) {
        values[language] = text;
      }
    });
    return LocalizedText(values);
  }

  final Map<String, String> values;

  /// Uses the requested language, then Hindi, then English.
  String resolve(String languageCode) {
    for (final String code in <String>[languageCode, 'hi', 'en']) {
      final String? value = values[code];
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return '';
  }

  @override
  bool operator ==(Object other) =>
      other is LocalizedText && mapEquals(other.values, values);

  @override
  int get hashCode => Object.hashAllUnordered(
    values.entries.map(
      (MapEntry<String, String> entry) => Object.hash(entry.key, entry.value),
    ),
  );
}
