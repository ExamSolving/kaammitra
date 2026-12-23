import 'package:kaammitra_mobile/core/localization/localized_text.dart';

class ServiceCategory {
  const ServiceCategory({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.keywords,
    required this.sortOrder,
    required this.isActive,
  });

  final String id;
  final LocalizedText name;
  final String iconKey;
  final List<String> keywords;
  final int sortOrder;
  final bool isActive;
}
