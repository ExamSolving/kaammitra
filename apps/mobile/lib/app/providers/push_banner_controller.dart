import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kaammitra_mobile/core/services/push_service.dart';

/// The message that lies on top of the open app at the moment.
final pushBannerProvider = NotifierProvider<PushBannerController, PushMessage?>(
  PushBannerController.new,
);

class PushBannerController extends Notifier<PushMessage?> {
  @override
  PushMessage? build() => null;

  /// A newer message replaces the one before; both stay in the list.
  void show(PushMessage message) => state = message;

  void hide(PushMessage message) {
    if (state == message) {
      state = null;
    }
  }
}
