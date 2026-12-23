import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:kaammitra_mobile/core/errors/app_failure.dart';
import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/features/legal/domain/entities/legal_notice.dart';
import 'package:kaammitra_mobile/features/legal/domain/repositories/legal_repository.dart';

/// The texts ship inside the app, so they can be read without internet.
class BundledLegalRepository implements LegalRepository {
  const BundledLegalRepository(this._bundle);

  static const String assetPath = 'assets/legal/notices_v1.json';

  final AssetBundle _bundle;

  @override
  Future<LegalNotice> getNotice(String id) async =>
      parseLegalNotice(await _bundle.loadString(assetPath), id);
}

LegalNotice parseLegalNotice(String source, String id) {
  final Object? notices = jsonDecode(source);
  final Object? sections = notices is Map<Object?, Object?>
      ? notices[id]
      : null;
  if (sections is! List<Object?>) {
    throw DataFailure('Legal notice $id is missing.');
  }
  return LegalNotice(
    id: id,
    sections: <LegalSection>[
      for (final Object? section in sections)
        if (section is Map<Object?, Object?>)
          LegalSection(
            title: _text(section['title']),
            body: _text(section['body']),
          ),
    ],
  );
}

LocalizedText _text(Object? value) => LocalizedText(<String, String>{
  if (value is Map<Object?, Object?>)
    for (final MapEntry<Object?, Object?> entry in value.entries)
      entry.key.toString(): entry.value.toString(),
});
