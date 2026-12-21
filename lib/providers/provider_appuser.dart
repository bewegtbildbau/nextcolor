import 'package:logger/logger.dart';

import 'dart:async';
import 'package:flutter/material.dart';

import 'package:nextcolor/constants/constants_database.dart';
import 'package:nextcolor/constants/constants_general.dart';
import 'package:nextcolor/data/doc_store.dart';

import 'package:firebase_auth/firebase_auth.dart'
    hide EmailAuthProvider, PhoneAuthProvider;

var logger = Logger();

enum PublicSubmissionResult { blocked, direct, pending }

/// The id of the single user in local mode.
const localUid = "local";

class AppUser extends ChangeNotifier {
  bool _loggedIn = false;

  bool get loggedIn => _loggedIn;

  String uid = ""; // through firebase, [localUid] in local mode
  String name = "";
  String emailAddress = "";
  String profilePhoto = "";

  bool initialized = false;

  bool hasSeenOnboarding = true;
  bool onboardingLoaded = false;

  bool _isAdmin = false;

  StreamSubscription<User?>? _authStateSubscription;
  StreamSubscription<User?>? _userChangesSubscription;

  AppUser();

  bool isAdmin() => _isAdmin;

  /// True in account mode (Firebase), false in local mode.
  bool get hasAccount => backend.isOnline;

  DocCollection get _users => backend.collection(firebaseUsers);

  fromUser(User user) {
    uid = user.uid;
    name = user.displayName ?? "";
    emailAddress = user.email ?? "";
    profilePhoto = user.photoURL ?? "";

    initialized = true;
  }

  Future<void> loadOnboardingFlag() async {
    // Cache-first so an unreachable network can never block app startup. The
    // user document has no snapshot listener, so we reconcile with the server
    // in the background to keep the admin / onboarding flags current.
    if (backend.isOnline) {
      try {
        final cached = await _users.get(uid, source: ReadSource.cache);
        if (cached != null) {
          _applyOnboardingDoc(cached);
          onboardingLoaded = true;
          notifyListeners();
          unawaited(_refreshOnboardingFromServer());
          return;
        }
      } catch (_) {
        // Nothing cached (fresh install / cache cleared) — fall through to server.
      }
    }

    try {
      _applyOnboardingDoc(await _users.get(uid));
    } catch (e) {
      logger.e("Error loading onboarding flag: $e");
      hasSeenOnboarding = false;
    }
    onboardingLoaded = true;
    notifyListeners();
  }

  void _applyOnboardingDoc(Doc? doc) {
    if (doc != null) {
      hasSeenOnboarding = doc.data['hasSeenOnboarding'] ?? false;
      _isAdmin = backend.isOnline && (doc.data['isAdmin'] ?? false);
    } else {
      hasSeenOnboarding = false;
      _isAdmin = false;
    }
  }

  Future<void> _refreshOnboardingFromServer() async {
    try {
      final doc = await _users.get(uid, source: ReadSource.server);
      final prevAdmin = _isAdmin;
      final prevOnboarding = hasSeenOnboarding;
      _applyOnboardingDoc(doc);
      if (_isAdmin != prevAdmin || hasSeenOnboarding != prevOnboarding) {
        notifyListeners();
      }
    } catch (e) {
      logger.d("Onboarding server refresh skipped: $e");
    }
  }

  Future<List<DateTime>> _recentSubmissions(String timestampField) async {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    final doc = await _users.get(uid);
    final raw = (doc?.data[timestampField] as List<dynamic>?) ?? [];
    return raw
        .map((t) => parseDateTime(t))
        .where((t) => t.isAfter(cutoff))
        .toList();
  }

  /// Checks the weekly submission limit without recording.
  /// Returns [PublicSubmissionResult.direct], [PublicSubmissionResult.pending],
  /// or [PublicSubmissionResult.blocked].
  Future<PublicSubmissionResult> checkPublicSubmission(
      String timestampField) async {
    try {
      final recent = await _recentSubmissions(timestampField);
      if (!isAdmin() && recent.length >= weeklyPublicSubmissionLimit) {
        return PublicSubmissionResult.blocked;
      }
      return isAdmin() || recent.length < weeklyPublicDirectSubmissionLimit
          ? PublicSubmissionResult.direct
          : PublicSubmissionResult.pending;
    } catch (e) {
      logger.e("Failed to check submission limit: $e");
      return PublicSubmissionResult.direct; // fail open
    }
  }

  /// Records a public submission timestamp after the user has confirmed.
  Future<void> recordPublicSubmission(String timestampField) async {
    try {
      final recent = await _recentSubmissions(timestampField);
      recent.add(DateTime.now());
      await _users.set(uid, {timestampField: recent}, merge: true);
    } catch (e) {
      logger.e("Failed to record submission: $e");
    }
  }

  Future<void> setHasSeenOnboarding(bool value) async {
    hasSeenOnboarding = value;
    notifyListeners();
    try {
      await _users.set(uid, {'hasSeenOnboarding': value}, merge: true);
    } catch (e) {
      logger.e("Error saving onboarding flag: $e");
    }
  }

  Future<void> init() async {
    if (!backend.isOnline) {
      if (_loggedIn) return;
      uid = localUid;
      initialized = true;
      _loggedIn = true;
      await loadOnboardingFlag();
      notifyListeners();
      return;
    }

    _authStateSubscription?.cancel();
    _userChangesSubscription?.cancel();

    _authStateSubscription =
        FirebaseAuth.instance.authStateChanges().listen((User? user) async {
      if (user != null) {
        _loggedIn = true;
        fromUser(user);
        logger.d("user login: ${user.toString()}");
        await loadOnboardingFlag();
      } else {
        _loggedIn = false;
        onboardingLoaded = false;
        hasSeenOnboarding = true;
        _isAdmin = false;
        logger.d("user logout");
        await backend.clearCache();
      }
      notifyListeners();
    });

    _userChangesSubscription =
        FirebaseAuth.instance.userChanges().listen((User? user) {
      if (user != null && _loggedIn) {
        final prevUid = uid;
        fromUser(user);
        if (prevUid != uid) {
          logger.d("user change");
          notifyListeners();
        }
      }
    });
  }

  @override
  void dispose() {
    _authStateSubscription?.cancel();
    _userChangesSubscription?.cancel();
    super.dispose();
  }
}
