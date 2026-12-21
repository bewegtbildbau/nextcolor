import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:logger/logger.dart';

import 'package:nextcolor/config/app_config.dart';
import 'package:nextcolor/data/doc_store.dart';

final _logger = Logger();

/// Reports a non-fatal error: to Crashlytics in account mode, to the log
/// in local mode.
void reportError(Object error, StackTrace? stack, {String? reason}) {
  if (useFirebase && backend.isOnline) {
    FirebaseCrashlytics.instance.recordError(error, stack, reason: reason);
  } else {
    _logger.e(reason ?? 'error', error: error, stackTrace: stack);
  }
}
