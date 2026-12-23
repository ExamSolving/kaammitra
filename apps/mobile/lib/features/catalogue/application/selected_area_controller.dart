import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';
import 'package:kaammitra_mobile/features/catalogue/application/catalogue_providers.dart';
import 'package:kaammitra_mobile/features/catalogue/domain/entities/service_area.dart';

/// Remembers the chosen place on this phone. Only its ID is stored.
class SelectedAreaController extends Notifier<String?> {
  @override
  String? build() =>
      ref.watch(preferencesStoreProvider).getString(PreferenceKeys.areaId);

  void select(ServiceArea area) {
    state = area.id;
    unawaited(
      ref
          .read(preferencesStoreProvider)
          .setString(PreferenceKeys.areaId, area.id),
    );
  }
}

final selectedAreaIdProvider =
    NotifierProvider<SelectedAreaController, String?>(
      SelectedAreaController.new,
    );

/// Null until a place is chosen, or when that place is no longer served.
final selectedAreaProvider = Provider<ServiceArea?>((ref) {
  final String? id = ref.watch(selectedAreaIdProvider);
  final List<ServiceArea> areas =
      ref.watch(activeAreasProvider).value ?? const <ServiceArea>[];
  for (final ServiceArea area in areas) {
    if (area.id == id) {
      return area;
    }
  }
  return null;
});
