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

  void select(ServiceArea area) => selectId(area.id);

  void selectId(String areaId) {
    state = areaId;
    unawaited(
      ref
          .read(preferencesStoreProvider)
          .setString(PreferenceKeys.areaId, areaId),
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
  return id == null ? null : ref.watch(areaByIdProvider(id));
});
