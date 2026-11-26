import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android's validated default network. Backend requests verify reachability separately.
class InternetConnectivity {
  static final Stream<bool> changes =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? const EventChannel('yatracanvas/connectivity')
            .receiveBroadcastStream()
            .where((value) => value is bool)
            .cast<bool>()
            .distinct()
      : const Stream<bool>.empty();
}
