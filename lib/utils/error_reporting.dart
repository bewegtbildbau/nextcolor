import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:logger/logger.dart';

import 'package:nextcolor/config/app_mode.dart';

final _logger = Logger();

/// Reports a non-fatal error: to Crashlytics if the user agreed to crash
/// reports, otherwise to the log.
void reportError(Object error, StackTrace? stack, {String? reason}) {
  if (crashReportsEnabled) {
    FirebaseCrashlytics.instance.recordError(error, stack, reason: reason);
  } else {
    _logger.e(reason ?? 'error', error: error, stackTrace: stack);
  }
}
