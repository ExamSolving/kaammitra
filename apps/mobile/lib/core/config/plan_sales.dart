import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether this version sells plans with Razorpay. The version for Google Play
/// does not: Google allows it only next to its own billing, see
/// docs/decisions/0026-plans-in-the-app.md. A build decides it, not a setting
/// on the server, so nothing can change after Google has checked the app.
final sellsPlansProvider = Provider<bool>(
  (ref) =>
      const bool.fromEnvironment('SELL_PLANS', defaultValue: !kReleaseMode),
);
