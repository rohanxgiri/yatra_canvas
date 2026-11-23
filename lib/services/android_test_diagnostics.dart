import 'package:flutter/foundation.dart';

const androidTestDiagnosticsEnabled = bool.fromEnvironment(
  'ENABLE_ANDROID_TEST_DIAGNOSTICS',
);

void androidAcceptanceEvent(String event) {
  if (!androidTestDiagnosticsEnabled ||
      kIsWeb ||
      defaultTargetPlatform != TargetPlatform.android) {
    return;
  }
  debugPrint('YC_ACCEPT $event');
}
