import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

import 'package:nextcolor/config/app_config.dart';
import 'package:nextcolor/data/doc_store.dart';
import 'package:nextcolor/data/firestore_backend.dart';
import 'package:nextcolor/data/local_backend.dart';
import 'package:nextcolor/firebase_options.dart';

/// The app runs in one of two modes:
/// - **account**: Firebase with sign-in, sync and shared data. Only in the
///   Firebase build ([useFirebase]).
/// - **local**: no account, everything stored on the device. Always in the
///   local build; in the Firebase build when the user picks "Use without
///   account".
///
/// In local mode the app does not start Firebase, so no crash reports are sent.
bool get accountMode => backend.isOnline;

const _modeFile = 'app_mode.json';
const _localOnlyKey = 'localOnly';
const _crashReportsKey = 'crashReports';

Future<File> _modeFilePath() async {
  final directory = await getApplicationDocumentsDirectory();
  return File('${directory.path}/$_modeFile');
}

Future<Map<String, dynamic>> _readChoices() async {
  try {
    final file = await _modeFilePath();
    if (!await file.exists()) return {};
    final data = jsonDecode(await file.readAsString());
    return data is Map<String, dynamic> ? data : {};
  } catch (e) {
    log('Could not read $_modeFile: $e');
    return {};
  }
}

Future<void> _saveChoice(String key, bool value) async {
  final choices = await _readChoices();
  final file = await _modeFilePath();
  await file.writeAsString(jsonEncode({...choices, key: value}));
}

/// Whether the user chose to use the Firebase build without an account.
Future<bool> loadLocalOnlyChoice() async =>
    (await _readChoices())[_localOnlyKey] == true;

Future<void> saveLocalOnlyChoice(bool localOnly) =>
    _saveChoice(_localOnlyKey, localOnly);

/// Whether the user agreed to send crash reports. Null until they were asked.
Future<bool?> loadCrashReportsChoice() async {
  final choice = (await _readChoices())[_crashReportsKey];
  return choice is bool ? choice : null;
}

Future<void> saveCrashReportsChoice(bool allowed) =>
    _saveChoice(_crashReportsKey, allowed);

bool? _crashReportsChoice;

/// The user's answer to [loadCrashReportsChoice], as loaded at startup or
/// changed since.
bool? get crashReportsChoice => _crashReportsChoice;

/// Crash reports are only sent in account mode and with the user's consent.
bool get crashReportsEnabled =>
    useFirebase && accountMode && _crashReportsChoice == true;

/// Saves and applies the user's answer. Only call in account mode.
Future<void> setCrashReportsChoice(bool allowed) async {
  _crashReportsChoice = allowed;
  await _setCrashReporting(allowed);
  try {
    await saveCrashReportsChoice(allowed);
  } catch (e) {
    log('Could not save the crash report choice: $e');
  }
}

/// Sets [backend] for the mode saved on the device. Call before the
/// providers are created.
Future<void> selectBackendFromSavedMode() async {
  final localOnly = !useFirebase || await loadLocalOnlyChoice();
  _crashReportsChoice = await loadCrashReportsChoice();
  await _selectBackend(localOnly: localOnly);
}

Future<void> _selectBackend({required bool localOnly}) async {
  if (localOnly) {
    if (_firebaseStarted) await _setCrashReporting(false);
    backend = LocalBackend();
  } else {
    await _startFirebase();
    backend = FirestoreBackend();
  }
}

/// Switches between account and local mode, saves the choice and rebuilds the
/// app so every provider starts fresh on the new backend.
Future<void> switchMode(BuildContext context, {required bool localOnly}) async {
  assert(useFirebase, 'Only the Firebase build has an account mode');
  await saveLocalOnlyChoice(localOnly);
  await _selectBackend(localOnly: localOnly);
  if (context.mounted) RestartableApp.restart(context);
}

bool _firebaseStarted = false;

Future<void> _startFirebase() async {
  if (!_firebaseStarted) {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);

    try {
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    } catch (e, st) {
      log('Firebase settings error: $e');
      log(st.toString());
    }

    try {
      await FirebaseAppCheck.instance.activate(
        // Play Integrity for release builds, the debug provider otherwise
        // (register the debug token printed in the log in the Firebase
        // console).
        androidProvider: kReleaseMode
            ? AndroidProvider.playIntegrity
            : AndroidProvider.debug,
      );
    } catch (e, st) {
      log('Firebase activate error: $e');
      log(st.toString());
    }
    _firebaseStarted = true;
  }
  await _setCrashReporting(_crashReportsChoice == true);
}

/// Crash reports are off by default (AndroidManifest.xml). Crashlytics
/// remembers this setting, so it is also switched off explicitly: earlier app
/// versions switched it on without asking.
Future<void> _setCrashReporting(bool enabled) async {
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(enabled);
  if (enabled) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } else {
    FlutterError.onError = FlutterError.presentError;
    PlatformDispatcher.instance.onError = null;
    // Otherwise crashes from before the consent are sent once it is given.
    await FirebaseCrashlytics.instance.deleteUnsentReports();
  }
}

/// Wraps the app so [restart] can rebuild it from scratch, e.g. after
/// switching modes.
class RestartableApp extends StatefulWidget {
  final Widget child;

  const RestartableApp({super.key, required this.child});

  static void restart(BuildContext context) =>
      context.findAncestorStateOfType<_RestartableAppState>()?.restart();

  @override
  State<RestartableApp> createState() => _RestartableAppState();
}

class _RestartableAppState extends State<RestartableApp> {
  Key _key = UniqueKey();

  void restart() => setState(() => _key = UniqueKey());

  @override
  Widget build(BuildContext context) =>
      KeyedSubtree(key: _key, child: widget.child);
}
