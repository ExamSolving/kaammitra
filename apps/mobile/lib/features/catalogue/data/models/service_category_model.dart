import 'package:kaammitra_mobile/core/localization/localized_text.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_category.dart';

/// Stored form of a service. Optional fields may be missing in older records.
abstract final class ServiceCategoryModel {
  static ServiceCategory fromMap(Object? source) {
    if (source is! Map<Object?, Object?>) {
      throw const FormatException('A service must be an object.');
    }
    final Object? id = source['id'];
    final Object? name = source['name'];
    if (id is! String || id.isEmpty || name is! Map<Object?, Object?>) {
      throw const FormatException('A service needs an id and a name.');
    }

    final Map<String, String> names = <String, String>{};
    name.forEach((Object? language, Object? text) {
      if (language is String && text is String) {
        names[language] = text;
      }
    });

    final Object? iconKey = source['iconKey'];
    final Object? keywords = source['keywords'];
    final Object? sortOrder = source['sortOrder'];
    return ServiceCategory(
      id: id,
      name: LocalizedText(names),
      iconKey: iconKey is String ? iconKey : id,
      keywords: keywords is List<Object?>
          ? keywords.whereType<String>().toList(growable: false)
          : const <String>[],
      sortOrder: sortOrder is num ? sortOrder.toInt() : 0,
      isActive: source['isActive'] == true,
    );
  }
}
