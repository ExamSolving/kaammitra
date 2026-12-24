import 'package:kaammitra_mobile/core/localization/localized_text.dart';

class ServiceCategory {
  const ServiceCategory({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.keywords,
    required this.sortOrder,
    required this.isActive,
    this.commonProblems = const <LocalizedText>[],
  });

  final String id;
  final LocalizedText name;
  final String iconKey;
  final List<String> keywords;
  final int sortOrder;
  final bool isActive;

  /// For example "fan not working". Customers can search for them.
  final List<LocalizedText> commonProblems;

  Iterable<String> get searchTexts => <String>[
    ...name.values.values,
    ...keywords,
    for (final LocalizedText problem in commonProblems)
      ...problem.values.values,
  ];
}
