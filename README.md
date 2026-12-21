# Nextcolor

A climbing and training log for Android. Log bouldering and climbing
sessions by gym grade colors or grades, track workouts, hangboard and
board sessions, and see your progress in charts per gym, crag, grade
system and exercise.

Nextcolor is on [Google Play](https://play.google.com/store/apps/details?id=app.nextcolor.nextcolor).
This repository is its source code.

<p>
  <img src="docs/screenshots/session.png" width="19%" alt="Logging a session">
  <img src="docs/screenshots/field_chart.png" width="19%" alt="Exercise chart">
  <img src="docs/screenshots/climbing_outside.png" width="19%" alt="Climbing outside stats">
  <img src="docs/screenshots/combined_graph.png" width="19%" alt="Combined grade graph">
  <img src="docs/screenshots/gym_stats.png" width="19%" alt="Gym stats">
</p>

## Building

You need [Flutter](https://docs.flutter.dev/get-started/install) (stable
channel) and the Android SDK. The app builds in two modes.

### Local mode (default)

No account and no server: everything is stored on the device in JSON files.
Shared activities and locations come read-only from `assets/catalog/`.
Needs no configuration:

    flutter run

Users can export and import their data as JSON from the drawer.

### Firebase mode (optional)

Accounts, cloud sync, a shared catalog that users add to, review of
submissions, notifications and admin tools. You need your own Firebase
project:

1. Create a Firebase project with an Android app. Enable Authentication
   (email/password), Cloud Firestore, Crashlytics and App Check (Play
   Integrity).
2. Download `google-services.json` to `android/app/google-services.json`.
3. Copy `config/dart_defines.example.json` to `config/dart_defines.json`
   and fill in your project's values. Both files are gitignored.
4. Copy `firestore.rules.example` to `firestore.rules`, put in your admin
   UIDs and deploy it (`firebase deploy --only firestore:rules`).
5. Run:

       flutter run --dart-define-from-file=config/dart_defines.json

Debug builds use the App Check debug provider: register the debug token the
app prints in logcat (`DebugAppCheckProvider`) in the Firebase console, or
Firestore denies every request.

Google Maps (`MAPS_API_KEY`) and Places (`PLACES_API_KEY`) are optional in
both modes. Without them the location screen shows no map, searches
OpenStreetMap instead and suggests no nearby gyms from Google.

### Updating the catalog for local mode

In the Firebase build, as an admin: drawer → Admin tools → "Export catalog
for local mode". Replace `assets/catalog/public_activities.json` and
`public_locations.json` with the shared files.

### Release builds

`flutter build apk --release` works without a signing key (it falls back to
the debug key, for testing). To sign with your own key, add
`android/key.properties` (gitignored):

    storePassword=...
    keyPassword=...
    keyAlias=...
    storeFile=/absolute/path/to/your-upload-key.jks

## Publishing your own version

The name Nextcolor and its logo stand for the original app. If you publish
a fork, give it your own name and:

- change the application ID `app.nextcolor.nextcolor`
  (`android/app/build.gradle`) and the app name (`android:label` in
  `android/app/src/main/AndroidManifest.xml`, and the logo in `assets/`),
- replace the links to nextcolor.app (privacy policy, terms, imprint), the
  feedback address and the newsletter link in `lib/screens/`,
- use your own Firebase project (see above).

## Development notes

See [docs/development.md](docs/development.md).

## License

Copyright (C) 2021–2026 Erik Schneider

This program is free software: you can redistribute it and/or modify it
under the terms of the GNU General Public License as published by the Free
Software Foundation, either version 3 of the License, or (at your option)
any later version. See [LICENSE](LICENSE).

**Additional permission under GNU GPL version 3 section 7:** If you modify
this program, or any covered work, by linking or combining it with Google
Play services, the Firebase SDKs or the Google Maps SDK for Android (or a
modified version of those libraries), containing parts covered by the
terms of their respective licenses, the licensors of this program grant you
additional permission to convey the resulting work.
