import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/storage/preferences_store.dart';

/// Which side of the app is open. This is a display preference, never a
/// permission. The backend decides what an account may do.
enum AppMode { customer, worker }

@immutable
class AppPreferences {
  const AppPreferences({
    this.languageCode,
    this.mode = AppMode.customer,
    this.startCompleted = false,
  });

  final String? languageCode;
  final AppMode mode;
  final bool startCompleted;

  AppPreferences copyWith({
    String? languageCode,
    AppMode? mode,
    bool? startCompleted,
  }) {
    return AppPreferences(
      languageCode: languageCode ?? this.languageCode,
      mode: mode ?? this.mode,
      startCompleted: startCompleted ?? this.startCompleted,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppPreferences &&
      other.languageCode == languageCode &&
      other.mode == mode &&
      other.startCompleted == startCompleted;

  @override
  int get hashCode => Object.hash(languageCode, mode, startCompleted);
}

class AppPreferencesController extends Notifier<AppPreferences> {
  @override
  AppPreferences build() {
    final PreferencesStore store = ref.watch(preferencesStoreProvider);
    return AppPreferences(
      languageCode: store.getString(PreferenceKeys.languageCode),
      mode: store.getString(PreferenceKeys.appMode) == AppMode.worker.name
          ? AppMode.worker
          : AppMode.customer,
      startCompleted: store.getString(PreferenceKeys.startCompleted) == 'true',
    );
  }

  void setLanguage(String languageCode) {
    state = state.copyWith(languageCode: languageCode);
    _save(PreferenceKeys.languageCode, languageCode);
  }

  void setMode(AppMode mode) {
    state = state.copyWith(mode: mode);
    _save(PreferenceKeys.appMode, mode.name);
  }

  void completeStart(AppMode mode) {
    state = state.copyWith(mode: mode, startCompleted: true);
    _save(PreferenceKeys.appMode, mode.name);
    _save(PreferenceKeys.startCompleted, 'true');
  }

  void _save(String key, String value) {
    unawaited(ref.read(preferencesStoreProvider).setString(key, value));
  }
}

final appPreferencesProvider =
    NotifierProvider<AppPreferencesController, AppPreferences>(
      AppPreferencesController.new,
    );
