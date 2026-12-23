import 'package:kaammitra_mobile/core/localization/localized_text.dart';

class LegalSection {
  const LegalSection({required this.title, required this.body});

  final LocalizedText title;
  final LocalizedText body;
}

class LegalNotice {
  const LegalNotice({required this.id, required this.sections});

  /// `privacy` or `terms`.
  final String id;
  final List<LegalSection> sections;
}
